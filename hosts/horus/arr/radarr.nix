{config, ...}: {
  services.radarr = {
    enable = true;
  };

  services.nginxProxy.virtualHosts."radarr.${config.site.domain}" = {
    useACMEHost = config.site.domain;
    forceSSL = true;
    locations."^~ /" = {
      proxyPass = "http://127.0.0.1:7878";
    };
  };

  environment.persistence."/persist/backup" = {
    directories = [
      {
        directory = "/var/lib/radarr";
        user = "radarr";
        group = "radarr";
        mode = "0755";
      }
    ];
  };
}
