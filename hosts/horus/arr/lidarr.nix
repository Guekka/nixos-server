_: {
  services.lidarr = {
    enable = true;
  };

  my.services.lidarr = {
    port = 8686;
    persistence."/persist/backup".directories = [
      {
        directory = "/var/lib/lidarr";
        user = "lidarr";
        group = "lidarr";
        mode = "0755";
      }
    ];
  };
}
