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
        after = ["calibre-web.service"];
        unitConfig = {
          Conflicts = "calibre-web.service";
          RequiresMountsFor = [libraryDir];
        };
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

  sops.secrets.${oidcSecretName}.restartUnits = ["calibre-web-nextgen.service"];
}
