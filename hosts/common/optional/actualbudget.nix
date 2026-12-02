{
  config,
  lib,
  ...
}: let
  dataDir = "/var/lib/actualbudget";
  port = 3750;
  version = "26.8.1";
  clientId = "actualbudget";
  client = (import ../oidc-clients.nix config.site.domain).${clientId};
  inherit (client) registration;
  clientSecretPath = config.sops.secrets.${config.my.nginxProxy.oidcClients.${clientId}.secretName}.path;
  authDomain = "auth.${config.site.domain}";
in {
  my.nginxProxy.oidcClients.${clientId}.secretSource = client.secretSource;

  my.services.actualbudget = {
    enable = lib.mkDefault false;
    user = "actualbudget";
    inherit (client) subdomain;
    inherit port;
    oidc = registration;
    # Native clients use Actual's OIDC flow and app API; a proxy gate or client
    # certificate would block those requests.
    access.ssoGate.enable = false;
    access.mTLS.enable = false;
    persistence."/persist/backup".directories = [
      {
        directory = dataDir;
      }
    ];
  };

  users.users.actualbudget = lib.mkIf config.my.services.actualbudget.enable {
    group = "actualbudget";
    isSystemUser = true;
  };
  users.groups.actualbudget = lib.mkIf config.my.services.actualbudget.enable {};

  virtualisation.oci-containers.containers.actualbudget = lib.mkIf config.my.services.actualbudget.enable {
    autoStart = true;
    image = "ghcr.io/actualbudget/actual-server:${version}";
    ports = ["127.0.0.1:${toString port}:5006"];
    volumes = [
      "${dataDir}/:/data"
      "${clientSecretPath}:/run/secrets/openid-client-secret:ro"
    ];
    environment = {
      ACTUAL_OPENID_CLIENT_ID = clientId;
      ACTUAL_OPENID_CLIENT_SECRET_FILE = "/run/secrets/openid-client-secret";
      ACTUAL_OPENID_DISCOVERY_URL = "https://${authDomain}/oauth2/openid/${clientId}/.well-known/openid-configuration";
      ACTUAL_OPENID_ENFORCE = "false";
      ACTUAL_OPENID_SERVER_HOSTNAME = registration.originLanding;
      ACTUAL_USER_CREATION_MODE = "login";
    };
  };
}
