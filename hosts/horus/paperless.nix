{
  config,
  lib,
  pkgs,
  ...
}: let
  port = 53214;
  clientId = "paperless";
  clientSecret = "paperless-oauth-client-secret";
  providerId = "kanidm";
  virtualHost = "paperless.${config.site.domain}";
  authDomain = "auth.${config.site.domain}";
  isHorus = config.networking.hostName == "horus";

  oidcProviderConfig = {
    openid_connect = {
      APPS = [
        {
          provider_id = providerId;
          name = "Kanidm";
          client_id = clientId;
          secret = config.sops.placeholder.${clientSecret};
          settings = {
            server_url = "https://${authDomain}/oauth2/openid/${clientId}/.well-known/openid-configuration";
            token_auth_method = "client_secret_basic";
          };
        }
      ];
      SCOPE = ["openid" "email" "profile" "groups_name"];
    };
  };

  postConsumeScript = pkgs.writeShellScript "post-consume.sh" ''
    # paperless sets new files as 700, we want them to be 750 so that nextcloud can read them
    # we process all files just in case, it's very fast anyway
    chmod -R 750 ${config.services.paperless.mediaDir}
  '';

  # systemd service has restricted file access, so we copy the script to a location where it can be executed
  postConsumeScriptPath = "${config.services.paperless.dataDir}/post-consume.sh";
in {
  config = lib.mkMerge [
    {
      my.services.paperless = {
        enable = isHorus;
        oidc = {
          displayName = "Paperless-ngx";
          originLanding = "https://${virtualHost}";
          originUrl = ["https://${virtualHost}/accounts/oidc/${providerId}/login/callback/"];
          basicSecretFile = config.sops.secrets.${clientSecret}.path;
          scopeMaps = {
            paperless_admins = ["email" "groups_name" "openid" "profile"];
            web_app_users = ["email" "groups_name" "openid" "profile"];
          };
        };
        access.ssoGate = {
          allowedGroups = ["paperless_admins"];
          excludedLocations = ["/api/"];
        };
        access.mTLS.enable = false;
      };

      sops.secrets.${clientSecret} = {
        key = clientSecret;
        sopsFile =
          if isHorus
          then ./secrets.yaml
          else ../pluto/secrets.yaml;
        format = "yaml";
        owner =
          if isHorus
          then "paperless"
          else "kanidm";
        group =
          if isHorus
          then "paperless"
          else "kanidm";
        mode = "0400";
      };
    }
    (lib.mkIf isHorus {
      services.paperless = {
        enable = true;
        settings = {
          PAPERLESS_URL = "https://${virtualHost}";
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
        environmentFile = config.sops.templates.paperless-oidc-env.path;
        inherit port;
        passwordFile = config.sops.secrets.paperless.path;
        consumptionDir = "/shared/edgar/documents/paperless";
        consumptionDirIsPublic = true;
      };

      sops.templates.paperless-oidc-env = {
        content = ''
          PAPERLESS_SOCIALACCOUNT_PROVIDERS='${builtins.toJSON oidcProviderConfig}'
        '';
        owner = "paperless";
        group = "paperless";
        mode = "0400";
      };

      # Make the post-consume script accessible to Paperless.
      systemd.tmpfiles.rules = [
        "L+ ${postConsumeScriptPath} - - - - ${postConsumeScript}"
      ];

      my.services.paperless = {
        upstream = "http://localhost:${toString port}";
        persistence."/persist/backup".directories = [
          {
            directory = config.services.paperless.dataDir;
            mode = "0750";
            user = "paperless";
            group = "paperless";
          }
        ];
      };

      services.postgresql = {
        ensureUsers = [
          {
            name = "paperless";
            ensureDBOwnership = true;
          }
        ];
        ensureDatabases = ["paperless"];
      };

      sops.secrets.paperless.sopsFile = ./secrets.yaml;
    })
  ];
}
