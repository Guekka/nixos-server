{
  pkgs,
  config,
  lib,
  ...
}: let
  appDir = "/var/lib/nextcloud";
  smtp = config.services.smtp;
  smtpFromConfigFile = "/run/nextcloud-smtp/from-config.json";
  webdavLocations = [
    "/remote.php/dav"
    "/remote.php/webdav"
    "/public.php/webdav"
    "/.well-known/caldav"
    "/.well-known/carddav"
  ];
in {
  services.nextcloud = {
    enable = true;
    package = pkgs.nextcloud35;

    hostName = "nc.${config.site.domain}";
    home = appDir;

    https = true;

    extraAppsEnable = true;
    extraApps = with pkgs.nextcloud35Packages.apps; {
      inherit bookmarks calendar contacts cospend deck forms polls tasks;
    };

    config = {
      # Nextcloud PostegreSQL database configuration, recommended over using SQLite
      dbtype = "pgsql";
      dbuser = "nextcloud";
      dbhost = "/run/postgresql";
      dbname = "nextcloud";
    };

    secrets = {
      mail_smtpname = smtp.usernameFile;
      mail_smtppassword = smtp.passwordFile;
    };
    secretFile = smtpFromConfigFile;

    settings = {
      # Further forces Nextcloud to use HTTPS
      overwriteProtocol = "https";

      mail_smtpmode = "smtp";
      mail_smtphost = smtp.host;
      mail_smtpport = smtp.port;
      mail_smtpsecure =
        if smtp.secure
        then "ssl"
        else "";
      mail_smtpauth = true;
    };
  };

  # Nextcloud splits its From address into a local part and a domain. Keep the
  # shared full address in SOPS, then split it at runtime rather than putting
  # either part in the Nix store.
  systemd.services = {
    nextcloud-smtp = {
      description = "Prepare Nextcloud SMTP sender settings";
      requires = ["sops-install-secrets.service"];
      after = ["sops-install-secrets.service"];
      before = ["nextcloud-setup.service" "phpfpm-nextcloud.service"];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        RuntimeDirectory = "nextcloud-smtp";
        RuntimeDirectoryMode = "0700";
        UMask = "0077";
      };
      script = ''
        ${pkgs.python3}/bin/python3 - ${lib.escapeShellArg smtp.fromAddressFile} "$RUNTIME_DIRECTORY/from-config.json" <<'PY'
        import json
        import pathlib
        import sys

        address = pathlib.Path(sys.argv[1]).read_text(encoding="utf-8").strip()
        local_part, separator, domain = address.rpartition("@")
        if not separator or not local_part or not domain:
            raise SystemExit("The shared SMTP From secret must be a complete email address")

        output = pathlib.Path(sys.argv[2])
        output.write_text(
            json.dumps({"mail_from_address": local_part, "mail_domain": domain}) + "\n",
            encoding="utf-8",
        )
        output.chmod(0o600)
        PY
      '';
    };

    phpfpm-nextcloud = {
      requires = ["nextcloud-smtp.service"];
      after = ["nextcloud-smtp.service"];
    };
  };

  sops.secrets.smtp-from.restartUnits = ["nextcloud-smtp.service" "phpfpm-nextcloud.service"];

  # Kept available for manual `nextcloud-occ` admin setup; the NixOS module no
  # longer bootstraps this account during installation.
  sops.secrets.nextcloud-pass = {
    sopsFile = ./secrets.yaml;
    owner = "nextcloud";
  };

  # Enable PostgreSQL
  services.postgresql = {
    # Ensure the database, user, and permissions always exist
    ensureDatabases = ["nextcloud"];
    ensureUsers = [
      {
        name = "nextcloud";
        ensureDBOwnership = true;
      }
    ];
  };

  # Give access to paperless files for external storage
  users.users.nextcloud.extraGroups = ["paperless"];

  # Ensure that postgres is running before running the setup
  systemd.services."nextcloud-setup" = {
    requires = ["nextcloud-smtp.service" "postgresql.service"];
    after = ["nextcloud-smtp.service" "postgresql.service"];
  };

  my.services.nextcloud = {
    hostname = config.services.nextcloud.hostName;
    access.ssoGate.excludedLocations = webdavLocations;
    persistence."/persist/backup".directories = [
      {
        directory = appDir;
        user = "nextcloud";
        group = "nextcloud";
        mode = "0700";
      }
    ];
  };
}
