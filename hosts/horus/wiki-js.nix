{config, ...}: {
  services.wiki-js = {
    enable = true;
    settings = {
      port = 3897;
      db = {
        host = "/run/postgresql";
        user = "wiki-js";
        type = "postgres";
      };
    };
  };

  my.services.wikiJs = {
    subdomain = "wiki";
    port = config.services.wiki-js.settings.port;
    access.ssoGate.enable = true;
    persistence."/persist/backup".directories = [
      {
        directory = "/var/lib/private/wiki-js";
        user = "wiki-js";
        group = "wiki-js";
      }
    ];
  };

  services.postgresql = {
    ensureUsers = [
      {
        name = "wiki-js";
        ensureDBOwnership = true;
      }
    ];
    ensureDatabases = [
      "wiki-js"
    ];
  };
}
