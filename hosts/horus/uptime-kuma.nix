_: {
  services.uptime-kuma = {
    enable = true;
  };

  my.services.uptimeKuma = {
    subdomain = "status";
    port = 3001;
    proxyWebsockets = true;
    persistence."/persist/backup".directories = [
      {
        directory = "/var/lib/private/uptime-kuma";
        user = "uptime-kuma";
        group = "uptime-kuma";
        mode = "0755";
      }
    ];
  };

  users = {
    users.uptime-kuma = {
      isSystemUser = true;
      group = "uptime-kuma";
    };
    groups.uptime-kuma = {};
  };
}
