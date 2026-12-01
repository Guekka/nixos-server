{config, ...}: let
  dataDir = "/var/lib/trilium";
  port = 42710;
in {
  services.trilium-server = {
    enable = true;
    inherit dataDir port;
  };

  services.nginxProxy.virtualHosts."trilium.${config.site.domain}" = {
    locations."/" = {
      proxyPass = "http://localhost:${toString port}";
      proxyWebsockets = true;
    };
    useACMEHost = config.site.domain;
  };

  environment.persistence."/persist/backup".directories = [
    {
      directory = dataDir;
      user = "trilium";
      group = "trilium";
    }
  ];
}
