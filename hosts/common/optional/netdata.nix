{config, ...}: {
  services.netdata = {
    enable = true;
  };

  services.nginxProxy.virtualHosts."netdata.${config.site.domain}" = {
    useACMEHost = config.site.domain;
    forceSSL = true;
    locations."^~ /" = {
      proxyPass = "http://127.0.0.1:19999";
      basicAuthFile = config.sops.secrets.netdata-password.path;
    };
  };

  sops.secrets.netdata-password = {
    sopsFile = ../secrets.yaml;
    owner = "nginx";
    group = "nginx";
  };

  environment.persistence."/persist/backup" = {
    directories = [
      {
        directory = "/var/lib/netdata";
        user = "netdata";
        group = "netdata";
        mode = "0755";
      }
    ];
  };
}
