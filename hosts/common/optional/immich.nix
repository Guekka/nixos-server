{
  config,
  lib,
  pkgs,
  ...
}: {
  services.nginx.virtualHosts."immich.${config.site.domain}" = {
    extraConfig = ''
      ## Per https://immich.app/docs/administration/reverse-proxy...
      client_max_body_size 50000M;
    '';

    useACMEHost = config.site.domain;
    forceSSL = true;

    locations."/" = {
      proxyPass = "http://${config.services.immich.host}:${toString config.services.immich.port}";
      proxyWebsockets = true;
    };
  };

  services.immich = {
    enable = true;
    package = pkgs.unstable.immich;
    settings.notifications.smtp = {
      enabled = true;
      from = "Immich <immich@bizel.fr>";
      replyTo = "immich@bizel.fr";
      transport = {
        inherit (config.bizel.smtp) host port secure ignoreCert username;
        password._secret = config.bizel.smtp.passwordFile;
      };
    };
    environment = {
      # Never unload models, it uses less than 1GB of RAM and is much more pleasant to use when searching
      MACHINE_LEARNING_MODEL_TTL = "0";
      MACHINE_LEARNING_MODEL_TTL_POLL_S = "0";

      MACHINE_LEARNING_MODEL_REVISION = "v2";
    };
  };

  # reduce hardening to allow hardware acceleration
  systemd.services.immich-server.serviceConfig = {
    PrivateDevices = lib.mkForce false;
    DeviceAllow = "/dev/dri/renderD128 rwm";
    SupplementaryGroups = [config.bizel.smtp.group];
  };

  environment.persistence."/persist/backup".directories = [
    {
      directory = config.services.immich.mediaLocation;
      user = "immich";
      group = "immich";
      mode = "0750";
    }
  ];

  # TODO
  /*
  services.borgmatic.configurations.default.exclude_patterns = [
    # The immich database is dumped, no need to backup the live data
    "/persist/backup/${immichAppdataRoot}"
    # Expensive to compute, but can be regenerated
    "/persist/backup/${immichPhotosWithoutLibrary}"
  ];
  */
}
