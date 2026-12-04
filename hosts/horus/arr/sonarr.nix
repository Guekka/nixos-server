_: {
  services.sonarr = {
    enable = true;
  };

  my.services.sonarr = {
    port = 8989;
    persistence."/persist/backup".directories = [
      {
        directory = "/var/lib/sonarr";
        user = "sonarr";
        group = "sonarr";
        mode = "0755";
      }
    ];
  };
}
