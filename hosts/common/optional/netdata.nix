_: {
  services.netdata = {
    enable = true;
  };

  my.services.netdata = {
    port = 19999;
    persistence."/persist/backup".directories = [
      {
        directory = "/var/lib/netdata";
        user = "netdata";
        group = "netdata";
        mode = "0755";
      }
    ];
  };
}
