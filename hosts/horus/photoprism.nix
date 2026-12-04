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

  my.services.photoprism = {
    subdomain = "photo";
    upstream = "http://${config.services.photoprism.address}:${toString config.services.photoprism.port}";
    proxyWebsockets = true;
    persistence."/persist/backup".directories = [
      {
        directory = "/var/lib/private/photoprism";
        user = "photoprism";
        group = "photoprism";
        mode = "0755";
      }
    ];
  };
}
