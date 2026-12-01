{
  pkgs,
  config,
  ...
}: let
  appDir = "/var/lib/nextcloud";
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

    settings = {
      # Further forces Nextcloud to use HTTPS
      overwriteProtocol = "https";
    };
  };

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
    requires = ["postgresql.service"];
    after = ["postgresql.service"];
  };

  my.services.nextcloud = {
    hostname = config.services.nextcloud.hostName;
    access.ssoGate.excludedLocations = [
      "/remote.php/dav"
      "/remote.php/webdav"
      "/public.php/webdav"
      "/.well-known/caldav"
      "/.well-known/carddav"
    ];
    access.mTLS.excludedLocations = [
      "/remote.php/dav"
      "/remote.php/webdav"
      "/public.php/webdav"
      "/.well-known/caldav"
      "/.well-known/carddav"
    ];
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
