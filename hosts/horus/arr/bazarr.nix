{config, ...}: {
  services.bazarr = {
    enable = true;
  };

  services.nginxProxy.virtualHosts."bazarr.${config.site.domain}" = {
    useACMEHost = config.site.domain;
    forceSSL = true;
    locations."^~ /" = {
      proxyPass = "http://127.0.0.1:6767";
    };
  };

  environment.persistence."/persist/backup" = {
    directories = [
      {
        directory = "/var/lib/bazarr";
        user = "bazarr";
        group = "bazarr";
        mode = "0755";
      }
    ];
  };
}
