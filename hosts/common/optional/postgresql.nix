{
  config,
  lib,
  pkgs,
  ...
}: {
  services.postgresql = {
    enable = true;
    # PostgreSQL 14 is removed in NixOS 26.11. PostgreSQL major upgrades
    # require `pg_upgrade`; migrate the existing /var/lib/postgresql/14 cluster
    # to 16 before activating this configuration.
    package = pkgs.postgresql_16;
  };

  services.postgresqlBackup = {
    enable = true;
    compression = "zstd";
    startAt = [];
  };

  systemd.services = let
    backup = config.services.postgresqlBackup;
    backupServices =
      if backup.backupAll
      then ["postgresqlBackup"]
      else map (database: "postgresqlBackup-${database}") backup.databases;
    backupUnits = map (service: "${service}.service") backupServices;
  in
    lib.genAttrs backupServices (_: {
      after = ["postgresql.target"];
      unitConfig.RequiresMountsFor = [backup.location];
    })
    // {
      borgmatic = {
        requires = backupUnits;
        after = backupUnits;
      };
      borgmatic-monitor.environment.BORGMATIC_CHECK_UNITS = lib.concatStringsSep " " backupUnits;
    };

  environment.persistence."/persist/backup" = {
    directories = [
      {
        directory = "/var/lib/postgresql";
        user = "postgres";
        group = "postgres";
        mode = "0750";
      }
      {
        directory = config.services.postgresqlBackup.location;
        user = "postgres";
        group = "postgres";
        mode = "0750";
      }
    ];
  };
}
