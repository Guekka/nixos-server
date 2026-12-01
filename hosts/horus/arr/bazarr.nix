_: {
  services.bazarr = {
    enable = true;
  };

  my.services.bazarr = {
    port = 6767;
    persistence."/persist/backup".directories = [
      {
        directory = "/var/lib/bazarr";
        user = "bazarr";
        group = "bazarr";
        mode = "0755";
      }
    ];
  };
}
