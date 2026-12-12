{
  pkgs,
  config,
  lib,
  ...
}: let
  port = 42428;
  dataDir = "/var/lib/karakeep";
  smtp = config.services.smtp;
  client = (import ../oidc-clients.nix config.site.domain).karakeep;
in {
  services.karakeep = {
    enable = true;
    package = pkgs.unstable.karakeep; # build failure on 26.05
    extraEnvironment = {
      PORT = builtins.toString port;
      DATA_DIR = dataDir;
      NEXTAUTH_URL = client.registration.originLanding;
      DISABLE_SIGNUPS = "false";
      DISABLE_NEW_RELEASE_CHECK = "true";
      OAUTH_WELLKNOWN_URL = "https://auth.${config.site.domain}/oauth2/openid/karakeep/.well-known/openid-configuration";
      OAUTH_CLIENT_ID = "karakeep";
      OAUTH_PROVIDER_NAME = "Kanidm";
    };
    environmentFile = config.sops.templates.karakeep-runtime-env.path;
  };

  # Command to upgrade meilisearch DB
  # systemd.services.meilisearch.serviceConfig.ExecStart = lib.mkForce "${lib.getExe pkgs.meilisearch} --config-file-path \${RUNTIME_DIRECTORY}/config.toml --experimental-dumpless-upgrade";

  sops.secrets.karakeep-env.sopsFile = ../secrets.yaml;

  # Karakeep accepts one environment file, so preserve its existing secrets
  # and append the shared SMTP settings in a SOPS-rendered runtime file.
  sops.templates.karakeep-runtime-env = {
    content = ''
      ${config.sops.placeholder.karakeep-env}
      SMTP_HOST=${smtp.host}
      SMTP_PORT=${toString smtp.port}
      SMTP_SECURE=${lib.boolToString smtp.secure}
      SMTP_USER=${config.sops.placeholder.smtp-username}
      SMTP_PASSWORD=${config.sops.placeholder.smtp-password}
      SMTP_FROM=${config.sops.placeholder.smtp-from}
    '';
    owner = "root";
    group = "root";
    mode = "0400";
  };

  my.services.karakeep = {
    inherit (client) subdomain;
    upstream = "http://localhost:${toString port}";
    proxyWebsockets = true;
    access.ssoGate.allowedGroups = ["karakeep_users"];
    persistence."/persist/backup".directories = [
      {
        directory = dataDir;
        user = "karakeep";
        group = "karakeep";
      }
    ];
  };
}
