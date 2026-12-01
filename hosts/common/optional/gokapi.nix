{config, ...}: {
  services.gokapi = {
    enable = true;
    environment = {
      GOKAPI_PORT = 59325;
    };
  };

  my.services.gokapi = {
    upstream = "http://localhost:${toString config.services.gokapi.environment.GOKAPI_PORT}";
    persistence."/persist/nobackup".directories = [
      {
        directory = "/var/lib/gokapi";
        user = "gokapi";
        group = "gokapi";
      }
    ];
  };
}
