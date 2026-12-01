{config, ...}: {
  services.netdata = {
    enable = true;
  };

  my.services.netdata = {
    port = 19999;
    nginx.locations."^~ /".basicAuthFile = config.sops.secrets.netdata-password.path;
    persistence."/persist/backup".directories = [
      {
        directory = "/var/lib/netdata";
        user = "netdata";
        group = "netdata";
        mode = "0755";
      }
    ];
  };

  sops.secrets.netdata-password = {
    sopsFile = ../secrets.yaml;
    owner = "nginx";
    group = "nginx";
  };
}
