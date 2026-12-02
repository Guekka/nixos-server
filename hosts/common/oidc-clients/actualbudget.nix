siteDomain: let
  subdomain = "actual";
  domain = "${subdomain}.${siteDomain}";
in {
  clientId = "actualbudget";
  inherit subdomain;
  secretSource = ../oidc-client-secrets.yaml;

  registration = {
    displayName = "Actual Budget";
    originLanding = "https://${domain}";
    originUrl = ["https://${domain}/openid/callback"];
    scopeMaps = {
      actualbudget_users = ["email" "groups_name" "openid" "profile"];
      web_app_users = ["email" "groups_name" "openid" "profile"];
    };
  };
}
