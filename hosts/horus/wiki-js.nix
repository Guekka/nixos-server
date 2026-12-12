{config, ...}: let
  smtp = config.services.smtp;
in {
  services.wiki-js = {
    enable = true;
    environmentFile = config.sops.templates.wiki-js-smtp-env.path;
    settings = {
      port = 3897;
      db = {
        host = "/run/postgresql";
        user = "wiki-js";
        type = "postgres";
      };
      mail = {
        enabled = true;
        host = "$(SMTP_HOST)";
        inherit (smtp) port secure;
        auth = {
          user = "$(SMTP_USERNAME)";
          pass = "$(SMTP_PASSWORD)";
        };
        senderName = "Wiki.js";
        senderEmail = "$(SMTP_FROM)";
      };
    };
  };

  sops.templates.wiki-js-smtp-env = {
    content = ''
      SMTP_HOST=${smtp.host}
      SMTP_USERNAME=${config.sops.placeholder.smtp-username}
      SMTP_PASSWORD=${config.sops.placeholder.smtp-password}
      SMTP_FROM=${config.sops.placeholder.smtp-from}
    '';
    owner = "root";
    group = "root";
    mode = "0400";
  };

  my.services.wikiJs = {
    subdomain = "wiki";
    port = config.services.wiki-js.settings.port;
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
