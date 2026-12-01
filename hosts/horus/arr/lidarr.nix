{config, ...}: {
  services.lidarr = {
    enable = true;
  };

  services.nginxProxy.virtualHosts."lidarr.${config.site.domain}" = {
    useACMEHost = config.site.domain;
    forceSSL = true;
    locations."^~ /" = {
      proxyPass = "http://127.0.0.1:8686";
    };
  };

  environment.persistence."/persist/backup" = {
    directories = [
      {
        directory = "/var/lib/lidarr";
        user = "lidarr";
        group = "lidarr";
        mode = "0755";
      }
    ];
  };
}
