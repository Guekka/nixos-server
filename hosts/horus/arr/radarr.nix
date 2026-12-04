_: {
  services.radarr = {
    enable = true;
  };

  my.services.radarr = {
    port = 7878;
    persistence."/persist/backup".directories = [
      {
        directory = "/var/lib/radarr";
        user = "radarr";
        group = "radarr";
        mode = "0755";
      }
    ];
  };
}
