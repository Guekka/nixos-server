_: {
  services.readarr = {
    enable = true;
  };

  my.services.readarr = {
    port = 8787;
    persistence."/persist/backup".directories = [
      {
        directory = "/var/lib/readarr";
        user = "readarr";
        group = "readarr";
        mode = "0755";
      }
    ];
  };
}
