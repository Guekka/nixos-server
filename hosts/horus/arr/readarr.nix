{config, ...}: {
  services.readarr = {
    enable = true;
  };

  services.nginxProxy.virtualHosts."readarr.${config.site.domain}" = {
    useACMEHost = config.site.domain;
    forceSSL = true;
    locations."^~ /" = {
      proxyPass = "http://127.0.0.1:8787";
    };
  };

  environment.persistence."/persist/backup" = {
    directories = [
      {
        directory = "/var/lib/readarr";
        user = "readarr";
        group = "readarr";
        mode = "0755";
      }
    ];
  };
}
