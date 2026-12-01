{
  config,
  lib,
  ...
}: let
  dataDir = "/var/lib/actualbudget";
  port = 3750;
  version = "26.8.1";
  clientId = "actualbudget";
  clientSecret = "actualbudget-oauth-client-secret";
  domain = "actual.${config.site.domain}";
  authDomain = "auth.${config.site.domain}";
in {
  my.services.actualbudget = {
    # Pluto imports this module to provision Kanidm's client; Horus enables the
    # Actual Budget service explicitly.
    enable = lib.mkDefault false;
    user = "actualbudget";
    subdomain = "actual";
    inherit port;
    oidc = {
      displayName = "Actual Budget";
      originLanding = "https://${domain}";
      originUrl = ["https://${domain}/openid/callback"];
      basicSecretFile = config.sops.secrets.${clientSecret}.path;
      scopeMaps = {
        actualbudget_users = ["email" "groups_name" "openid" "profile"];
        web_app_users = ["email" "groups_name" "openid" "profile"];
      };
    };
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

  sops.secrets.${clientSecret} = {
    key = clientSecret;
    format = "yaml";
    owner = "root";
    group = "oidc-clients";
    mode = "0440";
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
      "${config.sops.secrets.${clientSecret}.path}:/run/secrets/openid-client-secret:ro"
    ];
    environment = {
      ACTUAL_OPENID_CLIENT_ID = clientId;
      ACTUAL_OPENID_CLIENT_SECRET_FILE = "/run/secrets/openid-client-secret";
      ACTUAL_OPENID_DISCOVERY_URL = "https://${authDomain}/oauth2/openid/${clientId}/.well-known/openid-configuration";
      ACTUAL_OPENID_ENFORCE = "false";
      ACTUAL_OPENID_SERVER_HOSTNAME = "https://${domain}";
      ACTUAL_USER_CREATION_MODE = "login";
    };
  };
}
