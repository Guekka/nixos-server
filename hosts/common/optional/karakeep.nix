{
  pkgs,
  config,
  lib,
  ...
}: let
  port = 42428;
  dataDir = "/var/lib/karakeep";
  domain = "bookmarks.${config.site.domain}";
  protectVhost = import ../lib/protect-vhost.nix {inherit config lib;};
in
  lib.mkMerge [
    (protectVhost {
      inherit domain;
      allowedGroups = ["karakeep_users"];
    })
    {
      services.karakeep = {
        enable = true;
        package = pkgs.unstable.karakeep; # build failure on 26.05
        extraEnvironment = {
          PORT = builtins.toString port;
          DATA_DIR = dataDir;
          NEXTAUTH_URL = "https://${domain}";
          # Enable OIDC onboarding. Nginx restricts access to the Kanidm group first.
          DISABLE_SIGNUPS = "false";
          DISABLE_NEW_RELEASE_CHECK = "true";
          OAUTH_WELLKNOWN_URL = "https://auth.bizel.fr/oauth2/openid/karakeep/.well-known/openid-configuration";
          OAUTH_CLIENT_ID = "karakeep";
          OAUTH_PROVIDER_NAME = "Kanidm";
          # Existing users are linked by matching their email in trusted Kanidm.
          OAUTH_ALLOW_DANGEROUS_EMAIL_ACCOUNT_LINKING = "true";
        };
        environmentFile = config.sops.secrets.karakeep-env.path;
      };

      # Command to upgrade meilisearch DB
      # systemd.services.meilisearch.serviceConfig.ExecStart = lib.mkForce "${lib.getExe pkgs.meilisearch} --config-file-path \${RUNTIME_DIRECTORY}/config.toml --experimental-dumpless-upgrade";

      sops.secrets.karakeep-env.sopsFile = ../secrets.yaml;

      services.nginx.virtualHosts.${domain} = {
        locations."/" = {
          proxyPass = "http://localhost:${toString port}";
          proxyWebsockets = true;
        };
        useACMEHost = config.site.domain;
      };

      environment.persistence."/persist/backup".directories = [
        {
          directory = dataDir;
          user = "karakeep";
          group = "karakeep";
        }
      ];
    }
  ]
