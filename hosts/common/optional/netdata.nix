{config, ...}: let
  oidc =
    if config.networking.hostName == "pluto"
    then {
      displayName = "Netdata";
      originLanding = "https://netdata.${config.site.domain}";
      originUrl = ["https://netdata.${config.site.domain}/oauth2/callback"];
      basicSecretFile = config.sops.secrets.kanidm-netdata-oauth-client-secret.path;
      scopeMaps = {
        web_app_users = ["email" "groups_name" "openid" "profile"];
        paperless_admins = ["email" "groups_name" "openid" "profile"];
        grist_users = ["email" "groups_name" "openid" "profile"];
        karakeep_users = ["email" "groups_name" "openid" "profile"];
      };
    }
    else null;
in {
  services.netdata = {
    enable = true;
  };

  my.services.netdata = {
    port = 19999;
    inherit oidc;
    access.ssoGate.allowedGroups = ["web_app_users"];
    persistence."/persist/backup".directories = [
      {
        directory = "/var/lib/netdata";
        user = "netdata";
        group = "netdata";
        mode = "0755";
      }
    ];
  };
}
