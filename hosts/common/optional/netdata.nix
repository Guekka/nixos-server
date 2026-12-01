_: {
  services.netdata = {
    enable = true;
  };

  my.services.netdata = {
    port = 19999;
    access.ssoGate.enable = true;
    access.ssoGate.allowedGroups = ["web_app_users"];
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
