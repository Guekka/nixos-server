siteDomain: let
  clientSecret = "paperless-oauth-client-secret";
  providerId = "kanidm";
  virtualHost = "paperless.${siteDomain}";
in {
  clientId = "paperless";
  inherit clientSecret providerId;
  secret = {
    sopsFile = ../oidc-client-secrets.yaml;
    key = clientSecret;
    format = "yaml";
    owner = "root";
    group = "oidc-clients";
    mode = "0440";
  };

  registration = basicSecretFile: {
    displayName = "Paperless-ngx";
    originLanding = "https://${virtualHost}";
    originUrl = ["https://${virtualHost}/accounts/oidc/${providerId}/login/callback/"];
    inherit basicSecretFile;
    scopeMaps = {
      paperless_admins = ["email" "groups_name" "openid" "profile"];
      web_app_users = ["email" "groups_name" "openid" "profile"];
    };
  };
}
