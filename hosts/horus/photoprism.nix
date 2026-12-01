{config, ...}: {
  services.photoprism = {
    enable = true;
    passwordFile = config.sops.secrets.photoprismPass.path;

    originalsPath = "/shared/edgar/Pictures";
  };

  sops.secrets.photoprismPass = {
    sopsFile = ./secrets.yaml;
  };

  systemd.services.photoprism.environment = {
    PHOTOPRISM_SPONSOR = "true";
  };

  services.nginxProxy.virtualHosts."photo.${config.site.domain}" = {
    useACMEHost = config.site.domain;
    forceSSL = true;
    locations."^~ /" = {
      proxyPass = "http://${config.services.photoprism.address}:${toString config.services.photoprism.port}";
      proxyWebsockets = true;
    };
  };

  environment.persistence."/persist/backup" = {
    directories = [
      {
        directory = "/var/lib/private/photoprism";
        user = "photoprism";
        group = "photoprism";
        mode = "0755";
      }
    ];
  };
}
