{config, ...}: {
  services.sonarr = {
    enable = true;
  };

  services.nginxProxy.virtualHosts."sonarr.${config.site.domain}" = {
    useACMEHost = config.site.domain;
    forceSSL = true;
    locations."^~ /" = {
      proxyPass = "http://127.0.0.1:8989";
    };
  };

  environment.persistence."/persist/backup" = {
    directories = [
      {
        directory = "/var/lib/sonarr";
        user = "sonarr";
        group = "sonarr";
        mode = "0755";
      }
    ];
  };
}
