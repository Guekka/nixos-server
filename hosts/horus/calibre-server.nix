{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  port = 8083;
  clientId = "calibre";
  client = (import ../common/oidc-clients.nix config.site.domain).${clientId};
  inherit (client) registration;
  oidcSecretName = config.my.nginxProxy.oidcClients.${clientId}.secretName;
  authDomain = "auth.${config.site.domain}";
  appConfigDir = "/var/lib/calibre-web";
  libraryDir = "/shared/edgar/books";
  ingestDir = "/var/lib/calibre-web-ingest";
  appDb = "${appConfigDir}/app.db";
  rollbackDb = "${appDb}.pre-nextgen";
  smtp = config.services.smtp;
  smtpPython = pkgs.python3.withPackages (ps: [ps.cryptography]);
  smtpUseSsl =
    if smtp.secure
    then 2
    else if smtp.startTls
    then 1
    else 0;
  smtpConfigUpdate = pkgs.writeText "calibre-smtp-config.py" ''
    import os
    import sqlite3
    import sys

    from cryptography.fernet import Fernet

    config_dir, db_path, username_path, password_path, from_path, host, port, mail_use_ssl = sys.argv[1:]

    def read_secret(path):
        with open(path, encoding="utf-8") as secret_file:
            return secret_file.read().rstrip("\r\n")

    username = read_secret(username_path)
    password = read_secret(password_path)
    sender = read_secret(from_path)
    if not username or not password or not sender:
        raise SystemExit("Calibre SMTP requires non-empty shared SMTP secrets")

    os.makedirs(config_dir, mode=0o700, exist_ok=True)
    key_path = os.path.join(config_dir, ".key")
    try:
        key_fd = os.open(key_path, os.O_CREAT | os.O_EXCL | os.O_WRONLY, 0o600)
    except FileExistsError:
        pass
    else:
        with os.fdopen(key_fd, "wb") as key_file:
            key_file.write(Fernet.generate_key())
    os.chmod(key_path, 0o600)
    with open(key_path, "rb") as key_file:
        fernet = Fernet(key_file.read())

    connection = sqlite3.connect(db_path)
    connection.row_factory = sqlite3.Row
    try:
        columns = {row[1] for row in connection.execute("PRAGMA table_info(settings)")}
        if not columns:
            raise SystemExit("Calibre settings table is missing; refusing SMTP setup")
        setting = connection.execute("SELECT id FROM settings ORDER BY id LIMIT 1").fetchone()
        if setting is None:
            raise SystemExit("Calibre settings row is missing; refusing SMTP setup")
        setting_id = setting["id"]

        if "mail_password_e" not in columns:
            connection.execute("ALTER TABLE settings ADD COLUMN mail_password_e TEXT")
            columns.add("mail_password_e")
        if "config_ldap_serv_password_e" not in columns:
            connection.execute("ALTER TABLE settings ADD COLUMN config_ldap_serv_password_e TEXT")
            columns.add("config_ldap_serv_password_e")
            if "config_ldap_serv_password" in columns:
                ldap_row = connection.execute(
                    "SELECT config_ldap_serv_password FROM settings WHERE id = ?", (setting_id,)
                ).fetchone()
                if ldap_row and ldap_row[0]:
                    encrypted_ldap_password = fernet.encrypt(ldap_row[0].encode("utf-8")).decode("ascii")
                    connection.execute(
                        "UPDATE settings SET config_ldap_serv_password_e = ? WHERE id = ?",
                        (encrypted_ldap_password, setting_id),
                    )

        required_columns = {
            "mail_server",
            "mail_port",
            "mail_use_ssl",
            "mail_login",
            "mail_from",
            "mail_server_type",
        }
        missing_columns = required_columns - columns
        if missing_columns:
            raise SystemExit("Calibre mail settings schema is incomplete; refusing SMTP setup")

        values = {
            "mail_server": host,
            "mail_port": int(port),
            "mail_use_ssl": int(mail_use_ssl),
            "mail_login": username,
            "mail_from": sender,
            "mail_server_type": 0,
            "mail_password_e": fernet.encrypt(password.encode("utf-8")).decode("ascii"),
        }
        if "mail_password" in columns:
            values["mail_password"] = ""
        assignments = ", ".join('"' + name + '" = ?' for name in values)
        connection.execute(
            "UPDATE settings SET " + assignments + " WHERE id = ?",
            tuple(values.values()) + (setting_id,),
        )
        connection.commit()
    finally:
        connection.close()
  '';
  securitySql = ''
    UPDATE settings
    SET config_allow_reverse_proxy_header_login = 0,
        config_reverse_proxy_login_header_name = NULL,
        config_oauth_redirect_host = '${registration.originLanding}',
        config_calibre_dir = '${libraryDir}',
        config_port = ${toString port},
        config_uploading = 1,
        config_converterpath = '${lib.getExe' pkgs.unstable.calibre "ebook-convert"}',
        config_binariesdir = '${pkgs.unstable.calibre}/bin/',
        config_kepubifypath = '${pkgs.kepubify}/bin/kepubify';
  '';
in {
  imports = [inputs.calibre-web-nextgen.nixosModules.default];

  services.calibre-web-nextgen = {
    enable = true;
    package =
      inputs.calibre-web-nextgen.packages.${pkgs.stdenv.hostPlatform.system}.default.overrideAttrs
      (old: {
        patches = (old.patches or []) ++ [../../pkgs/patches/calibre-web-nextgen-pkce.patch];
      });
    inherit port ingestDir;
    configDir = appConfigDir;
    inherit libraryDir;
    listenAddress = "127.0.0.1";
    environment = {
      TRUSTED_PROXY_COUNT =
        if config.my.services.calibre.cloudflare
        then "2"
        else "1";
      GENERIC_OAUTH_ENABLED = "true";
      GENERIC_OAUTH_CLIENT_ID = clientId;
      GENERIC_OAUTH_CLIENT_SECRET_FILE = config.sops.secrets.${oidcSecretName}.path;
      GENERIC_OAUTH_SERVER_URL = "https://${authDomain}/oauth2/openid/${clientId}";
      GENERIC_OAUTH_AUTH_URL = "https://${authDomain}/ui/oauth2";
      GENERIC_OAUTH_TOKEN_URL = "https://${authDomain}/oauth2/token";
      GENERIC_OAUTH_USERINFO_URL = "https://${authDomain}/oauth2/openid/${clientId}/userinfo";
      GENERIC_OAUTH_SCOPE = "openid email profile groups_name";
      GENERIC_OAUTH_USERNAME_MAPPER = "preferred_username";
      GENERIC_OAUTH_EMAIL_MAPPER = "email";
      GENERIC_OAUTH_LOGIN_BUTTON = "Sign in with Kanidm";
      GENERIC_OAUTH_GROUP_CLAIM = "groups";
      GENERIC_OAUTH_REQUIRE_GROUP = "true";
      GENERIC_OAUTH_ALLOWED_GROUPS = "web_app_users";
    };
  };

  systemd = {
    tmpfiles.rules = [
      "d ${ingestDir} 0750 calibre-web calibre-web - -"
    ];
    services.calibre-web-nextgen = lib.mkMerge [
      {
        after = ["calibre-web.service" "sops-install-secrets.service"];
        requires = ["sops-install-secrets.service"];
        unitConfig = {
          Conflicts = "calibre-web.service";
          RequiresMountsFor = [libraryDir];
        };
        serviceConfig.SupplementaryGroups = [smtp.group];
        # Preserve the old app database before NextGen's first-start setup can
        # add or migrate schema. Restore this file after stopping NextGen to roll back.
        preStart = lib.mkBefore ''
          if [ -s ${lib.escapeShellArg appDb} ] && [ ! -e ${lib.escapeShellArg rollbackDb} ]; then
            (
              umask 077
              ${pkgs.sqlite}/bin/sqlite3 -bail ${lib.escapeShellArg appDb} ".backup ${rollbackDb}"
            )
          fi
        '';
      }
      {
        preStart = lib.mkAfter ''
          # NextGen adds this column during app startup, but this preStart SQL
          # needs it before the app can run. Mirror that migration here first.
          if ! ${pkgs.sqlite}/bin/sqlite3 -readonly ${lib.escapeShellArg appDb} \
            'SELECT config_oauth_redirect_host FROM settings LIMIT 0;' >/dev/null 2>&1; then
            ${pkgs.sqlite}/bin/sqlite3 -bail ${lib.escapeShellArg appDb} \
              "ALTER TABLE settings ADD column 'config_oauth_redirect_host' String"
          fi
          ${pkgs.sqlite}/bin/sqlite3 -bail ${lib.escapeShellArg appDb} ${lib.escapeShellArg securitySql}
          ${smtpPython}/bin/python3 ${smtpConfigUpdate} \
            ${lib.escapeShellArg appConfigDir} \
            ${lib.escapeShellArg appDb} \
            ${lib.escapeShellArg smtp.usernameFile} \
            ${lib.escapeShellArg smtp.passwordFile} \
            ${lib.escapeShellArg smtp.fromAddressFile} \
            ${lib.escapeShellArg smtp.host} \
            ${toString smtp.port} \
            ${toString smtpUseSsl}
        '';
      }
    ];
  };

  my.services.calibre = {
    user = "calibre-web";
    inherit port;
    inherit (client) subdomain;
    oidc = registration;
    oidcSecretSource = client.secretSource;
    access.ssoGate.enable = false;
    nginx.extraConfig = ''
      underscores_in_headers off;
      ignore_invalid_headers on;

      # Kobo sync uses its own token authentication.
      proxy_busy_buffers_size   1024k;
      proxy_buffers   4 512k;
      proxy_buffer_size   1024k;

      # allow large books
      client_body_in_file_only clean;
      client_body_buffer_size 32K;

      client_max_body_size 300M;

      sendfile on;
      send_timeout 300s;
    '';
    nginx.locations."^~ /".extraConfig = ''
      # The reused Calibre-Web database enabled header login. Native OIDC
      # handles authentication now; do not forward client-supplied auth headers.
      proxy_set_header X-User "";
      proxy_set_header X-Email "";
      proxy_set_header Remote-User "";
    '';
    persistence."/persist/backup".directories = [
      {
        directory = appConfigDir;
        mode = "0750";
        user = "calibre-web";
        group = "calibre-web";
      }
      {
        directory = ingestDir;
        mode = "0750";
        user = "calibre-web";
        group = "calibre-web";
      }
    ];
  };

  sops.secrets.smtp-username.restartUnits = ["calibre-web-nextgen.service"];
  sops.secrets.smtp-password.restartUnits = ["calibre-web-nextgen.service"];
  sops.secrets.smtp-from.restartUnits = ["calibre-web-nextgen.service"];
  sops.secrets.${oidcSecretName}.restartUnits = ["calibre-web-nextgen.service"];
}
