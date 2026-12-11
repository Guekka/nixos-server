# App hosts use this data to configure login; the Kanidm host uses it to
# register clients. Neither role needs to import the other's service modules.
# Entries without a shared secret source use the consuming host's SOPS file.
siteDomain: let
  secretSource = ./oidc-client-secrets.yaml;
  actualSubdomain = "actual";
  actualOrigin = "https://${actualSubdomain}.${siteDomain}";
  calibreSubdomain = "calibre";
  calibreOrigin = "https://${calibreSubdomain}.${siteDomain}";
  paperlessOrigin = "https://paperless.${siteDomain}";
  immichOrigin = "https://immich.${siteDomain}";
  trekOrigin = "https://trek.${siteDomain}";
  karakeepSubdomain = "bookmarks";
  karakeepOrigin = "https://${karakeepSubdomain}.${siteDomain}";
  ssoEndpoint = import ./sso-endpoint.nix siteDomain;
  paperlessProvider = "kanidm";
  basicScopes = ["email" "openid" "profile"];
  groupScopes = ["email" "groups_name" "openid" "profile"];
in {
  actualbudget = {
    subdomain = actualSubdomain;
    inherit secretSource;
    registration = {
      displayName = "Actual Budget";
      imageFile = ./launcher-icons/actualbudget.svg;
      originLanding = actualOrigin;
      originUrl = ["${actualOrigin}/openid/callback"];
      scopeMaps = {
        actualbudget_users = groupScopes;
        web_app_users = groupScopes;
      };
    };
  };

  calibre = {
    subdomain = calibreSubdomain;
    inherit secretSource;
    registration = {
      displayName = "Calibre-Web NextGen";
      originLanding = calibreOrigin;
      originUrl = ["${calibreOrigin}/login/generic/authorized"];
      scopeMaps.web_app_users = groupScopes;
    };
  };

  immich.registration = {
    displayName = "Immich";
    imageFile = ./launcher-icons/immich.svg;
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

  karakeep = {
    subdomain = karakeepSubdomain;
    registration = {
      displayName = "Karakeep";
      imageFile = ./launcher-icons/karakeep.svg;
      originLanding = karakeepOrigin;
      originUrl = ["${karakeepOrigin}/api/auth/callback/custom"];
      public = true;
      scopeMaps = {
        karakeep_users = basicScopes;
        web_app_users = basicScopes;
      };
    };
  };

  netdata.registration = {
    displayName = "Shared SSO";
    imageFile = ./launcher-icons/netdata.svg;
    originLanding = "https://${ssoEndpoint.publicDomain}";
    originUrl = [ssoEndpoint.redirectUrl];
    scopeMaps = {
      web_app_users = groupScopes;
      paperless_admins = groupScopes;
      grist_users = groupScopes;
      karakeep_users = groupScopes;
      kanidm_admin_ui_users = groupScopes;
    };
  };

  paperless = {
    providerId = paperlessProvider;
    inherit secretSource;
    registration = {
      displayName = "Paperless-ngx";
      imageFile = ./launcher-icons/paperless.svg;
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
    imageFile = ./launcher-icons/trek.svg;
    originLanding = trekOrigin;
    originUrl = ["${trekOrigin}/api/auth/oidc/callback"];
    scopeMaps.web_app_users = basicScopes;
  };
}
