# Horus uses this data to configure the apps; Pluto uses it to register their
# clients in Kanidm. Sharing only data lets each host configure its own role
# without importing the other host's service modules.
siteDomain: let
  secretSource = ./oidc-client-secrets.yaml;
  actualSubdomain = "actual";
  actualOrigin = "https://${actualSubdomain}.${siteDomain}";
  paperlessOrigin = "https://paperless.${siteDomain}";
  paperlessProvider = "kanidm";
  scopes = ["email" "groups_name" "openid" "profile"];
in {
  actualbudget = {
    subdomain = actualSubdomain;
    inherit secretSource;
    registration = {
      displayName = "Actual Budget";
      originLanding = actualOrigin;
      originUrl = ["${actualOrigin}/openid/callback"];
      scopeMaps = {
        actualbudget_users = scopes;
        web_app_users = scopes;
      };
    };
  };

  paperless = {
    providerId = paperlessProvider;
    inherit secretSource;
    registration = {
      displayName = "Paperless-ngx";
      originLanding = paperlessOrigin;
      originUrl = ["${paperlessOrigin}/accounts/oidc/${paperlessProvider}/login/callback/"];
      scopeMaps = {
        paperless_admins = scopes;
        web_app_users = scopes;
      };
    };
  };
}
