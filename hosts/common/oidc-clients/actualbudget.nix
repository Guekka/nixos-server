{
  config,
  lib,
  ...
}: let
  clientSecret = "actualbudget-oauth-client-secret";
  domain = "actual.${config.site.domain}";
in {
  sops.secrets.${clientSecret} = {
    sopsFile = ../oidc-client-secrets.yaml;
    key = clientSecret;
    format = "yaml";
    owner = "root";
    group = "oidc-clients";
    mode = "0440";
  };

  # This per-app OIDC definition is shared by the app host and the Kanidm host.
  # Keep the service disabled on hosts that import it only for client provisioning.
  my.services.actualbudget = {
    enable = lib.mkDefault false;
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
  };
}
