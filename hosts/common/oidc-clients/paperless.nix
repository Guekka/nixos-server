{
  config,
  lib,
  ...
}: let
  clientSecret = "paperless-oauth-client-secret";
  providerId = "kanidm";
  virtualHost = "paperless.${config.site.domain}";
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
  my.services.paperless = {
    enable = lib.mkDefault false;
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
  };
}
