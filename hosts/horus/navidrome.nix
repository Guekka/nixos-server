{config, ...}: {
  services.navidrome = {
    enable = true;
    settings = {
      MusicFolder = "/shared/edgar/music";
    };
  };

  my.services.navidrome = {
    upstream = "http://${config.services.navidrome.settings.Address}:${toString config.services.navidrome.settings.Port}";
    persistence."/persist/backup".directories = [
      {
        directory = "/var/lib/private/navidrome";
        mode = "0755";
        user = "navidrome";
        group = "navidrome";
      }
    ];
  };
}
