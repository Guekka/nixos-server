siteDomain: let
  providerId = "kanidm";
  virtualHost = "paperless.${siteDomain}";
in {
  clientId = "paperless";
  inherit providerId;
  secretSource = ../oidc-client-secrets.yaml;

  registration = {
    displayName = "Paperless-ngx";
    originLanding = "https://${virtualHost}";
    originUrl = ["https://${virtualHost}/accounts/oidc/${providerId}/login/callback/"];
    scopeMaps = {
      paperless_admins = ["email" "groups_name" "openid" "profile"];
      web_app_users = ["email" "groups_name" "openid" "profile"];
    };
  };
}
