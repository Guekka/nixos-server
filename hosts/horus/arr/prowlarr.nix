_: {
  services.prowlarr = {
    enable = true;
  };

  my.services.prowlarr = {
    port = 9696;
    persistence."/persist/backup".directories = [
      {
        directory = "/var/lib/private/prowlarr";
        user = "prowlarr";
        group = "prowlarr";
        mode = "0755";
      }
    ];
  };

  users.users.prowlarr = {
    group = "prowlarr";
    isSystemUser = true;
  };
  users.groups.prowlarr = {};
}
