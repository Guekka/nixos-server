# App hosts use this data to configure login; the Kanidm host uses it to
# register clients. Neither role needs to import the other's service modules.
# Entries without a shared secret source use the consuming host's SOPS file.
siteDomain: let
  secretSource = ./oidc-client-secrets.yaml;
  actualSubdomain = "actual";
  actualOrigin = "https://${actualSubdomain}.${siteDomain}";
  paperlessOrigin = "https://paperless.${siteDomain}";
  immichOrigin = "https://immich.${siteDomain}";
  trekOrigin = "https://trek.${siteDomain}";
  paperlessProvider = "kanidm";
  basicScopes = ["email" "openid" "profile"];
  groupScopes = ["email" "groups_name" "openid" "profile"];
in {
  actualbudget = {
    subdomain = actualSubdomain;
    inherit secretSource;
    registration = {
      displayName = "Actual Budget";
      originLanding = actualOrigin;
      originUrl = ["${actualOrigin}/openid/callback"];
      scopeMaps = {
        actualbudget_users = groupScopes;
        web_app_users = groupScopes;
      };
    };
  };

  immich.registration = {
    displayName = "Immich";
    originLanding = immichOrigin;
    originUrl = [
      "${immichOrigin}/auth/login"
      "${immichOrigin}/user-settings"
      "app.immich:///oauth-callback"
    ];
    scopeMaps = {
      immich_users = basicScopes;
      web_app_users = basicScopes;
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
        paperless_admins = groupScopes;
        web_app_users = groupScopes;
      };
    };
  };

  trek.registration = {
    displayName = "TREK";
    originLanding = trekOrigin;
    originUrl = ["${trekOrigin}/api/auth/oidc/callback"];
    scopeMaps.web_app_users = basicScopes;
  };
}
