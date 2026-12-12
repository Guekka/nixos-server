{
  config,
  pkgs,
  lib,
  ...
}: let
  port = 53214;
  clientId = "paperless";
  client = (import ../common/oidc-clients.nix config.site.domain).${clientId};
  inherit (client) providerId registration;
  authDomain = "auth.${config.site.domain}";
  smtp = config.services.smtp;

  oidcProviderConfig = {
    openid_connect = {
      APPS = [
        {
          provider_id = providerId;
          name = "Kanidm";
          client_id = clientId;
          secret = config.sops.placeholder.${config.my.nginxProxy.oidcClients.${clientId}.secretName};
          settings = {
            server_url = "https://${authDomain}/oauth2/openid/${clientId}/.well-known/openid-configuration";
            token_auth_method = "client_secret_basic";
            # Django-allauth defaults PKCE off; Kanidm enforces it for this client.
            oauth_pkce_enabled = true;
          };
        }
      ];
      SCOPE = ["openid" "email" "profile" "groups_name"];
    };
  };

  postConsumeScript = pkgs.writeShellScript "post-consume.sh" ''
    # Paperless sets new files as 700; Nextcloud needs 750 to read them.
    chmod -R 750 ${config.services.paperless.mediaDir}
  '';

  postConsumeScriptPath = "${config.services.paperless.dataDir}/post-consume.sh";
in {
  my.services.paperless = {
    user = "paperless";
    oidc = registration;
    oidcSecretSource = client.secretSource;
    access.ssoGate = {
      allowWebAppUsers = true;
      allowedGroups = ["paperless_admins"];
      excludedLocations = ["/api/"];
    };
    upstream = "http://localhost:${toString port}";
    persistence = {
      "/persist/backup".directories = [
        {
          directory = config.services.paperless.dataDir;
          mode = "0750";
        }
      ];
    };
  };
  services.paperless = {
    enable = true;
    consumptionDir = "/shared/edgar/documents/paperless";
    consumptionDirIsPublic = true;
    settings = {
      PAPERLESS_URL = registration.originLanding;
      PAPERLESS_OCR_LANGUAGE = "fra+eng";
      PAPERLESS_OCR_USER_ARGS = ''
        {
          "invalidate_digital_signatures": true
        }
      '';
      PAPERLESS_DBENGINE = "postgresql";
      PAPERLESS_DBHOST = "/run/postgresql";
      PAPERLESS_DBPORT = "5432";
      PAPERLESS_DBNAME = "paperless";
      PAPERLESS_DBUSER = "paperless";
      PAPERLESS_CONSUMER_RECURSIVE = true;
      PAPERLESS_CONSUMER_SUBDIRS_AS_TAGS = true;
      PAPERLESS_FILENAME_FORMAT = "{{ owner_username }}/{{ document_type }}/{{ correspondent }}/{{ created_year }} - {{ title }}";
      PAPERLESS_FILENAME_FORMAT_REMOVE_NONE = true;
      PAPERLESS_POST_CONSUME_SCRIPT = postConsumeScriptPath;
      PAPERLESS_APPS = "allauth.socialaccount.providers.openid_connect";
      PAPERLESS_SOCIAL_AUTO_SIGNUP = true;
      PAPERLESS_SOCIALACCOUNT_ALLOW_SIGNUPS = true;
      PAPERLESS_SOCIAL_ACCOUNT_SYNC_SUPERUSER_GROUP = "paperless_admins";
    };
    environmentFile = config.sops.templates.paperless-env.path;
    inherit port;
    passwordFile = config.sops.secrets.paperless.path;
  };

  sops.secrets.paperless.sopsFile = ./secrets.yaml;

  sops.templates = {
    paperless-env = {
      content = ''
        PAPERLESS_SOCIALACCOUNT_PROVIDERS='${builtins.toJSON oidcProviderConfig}'
        PAPERLESS_EMAIL_HOST=${smtp.host}
        PAPERLESS_EMAIL_PORT=${toString smtp.port}
        PAPERLESS_EMAIL_HOST_USER=${config.sops.placeholder.smtp-username}
        PAPERLESS_EMAIL_HOST_PASSWORD=${config.sops.placeholder.smtp-password}
        PAPERLESS_EMAIL_FROM=${config.sops.placeholder.smtp-from}
        PAPERLESS_EMAIL_USE_TLS=${lib.boolToString smtp.startTls}
        PAPERLESS_EMAIL_USE_SSL=${lib.boolToString smtp.secure}
      '';
      owner = "paperless";
      group = "paperless";
      mode = "0400";
      # All Paperless units consume this file; reload their process environments on change.
      restartUnits = [
        "paperless-web.service"
        "paperless-task-queue.service"
        "paperless-scheduler.service"
        "paperless-consumer.service"
      ];
    };
  };

  systemd.services = {
    paperless-web.restartTriggers = [config.sops.templates.paperless-env.file];
    paperless-task-queue.restartTriggers = [config.sops.templates.paperless-env.file];
    paperless-scheduler.restartTriggers = [config.sops.templates.paperless-env.file];
    paperless-consumer.restartTriggers = [config.sops.templates.paperless-env.file];
  };

  systemd.tmpfiles.rules = [
    "L+ ${postConsumeScriptPath} - - - - ${postConsumeScript}"
  ];

  services.postgresql = {
    ensureUsers = [
      {
        name = "paperless";
        ensureDBOwnership = true;
      }
    ];
    ensureDatabases = ["paperless"];
  };
}
