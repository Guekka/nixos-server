siteDomain: let
  clientSecret = "actualbudget-oauth-client-secret";
  subdomain = "actual";
  domain = "${subdomain}.${siteDomain}";
in {
  clientId = "actualbudget";
  inherit clientSecret subdomain;
  secret = {
    sopsFile = ../oidc-client-secrets.yaml;
    key = clientSecret;
    format = "yaml";
    owner = "root";
    group = "oidc-clients";
    mode = "0440";
  };

  registration = basicSecretFile: {
    displayName = "Actual Budget";
    originLanding = "https://${domain}";
    originUrl = ["https://${domain}/openid/callback"];
    inherit basicSecretFile;
    scopeMaps = {
      actualbudget_users = ["email" "groups_name" "openid" "profile"];
      web_app_users = ["email" "groups_name" "openid" "profile"];
    };
  };
}
