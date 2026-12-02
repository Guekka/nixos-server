{config, ...}: let
  endpoint = import ../sso-endpoint.nix config.site.domain;
  clientSecret = "kanidm-netdata-oauth-client-secret";
in {
  my.services.netdata.oidc = {
    displayName = "Netdata";
    originLanding = "https://${endpoint.publicDomain}";
    originUrl = [endpoint.redirectUrl];
    basicSecretFile = config.sops.secrets.${clientSecret}.path;
    scopeMaps = {
      web_app_users = ["email" "groups_name" "openid" "profile"];
      paperless_admins = ["email" "groups_name" "openid" "profile"];
      grist_users = ["email" "groups_name" "openid" "profile"];
      karakeep_users = ["email" "groups_name" "openid" "profile"];
    };
  };
}
