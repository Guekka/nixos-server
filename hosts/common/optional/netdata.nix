{
  config,
  lib,
  ...
}: let
  sopsFile = config.my.services.netdata.oidcSecretSource;
  hostsSsoGate = sopsFile != null;
  endpoint = import ../sso-endpoint.nix config.site.domain;
  clientId = "netdata";
  clientSecret = config.my.nginxProxy.oidcClients.${clientId}.secretName;
  scopes = ["email" "groups_name" "openid" "profile"];
in {
  services.netdata.enable = true;

  services.oauth2-proxy = lib.mkIf hostsSsoGate {
    clientID = clientId;
    clientSecretFile = config.sops.secrets.${clientSecret}.path;
    oidcIssuerUrl = "https://auth.${config.site.domain}/oauth2/openid/${clientId}";
    cookie.secretFile = config.sops.secrets.netdata-oauth-cookie-secret.path;
  };

  my.services.netdata = {
    port = 19999;
    persistence."/persist/backup".directories = [
      {
        directory = "/var/lib/netdata";
        user = "netdata";
        group = "netdata";
        mode = "0755";
      }
    ];

    oidc = lib.mkIf hostsSsoGate {
      displayName = "Netdata";
      originLanding = "https://${endpoint.publicDomain}";
      originUrl = [endpoint.redirectUrl];
      scopeMaps = lib.genAttrs ["web_app_users" "paperless_admins" "grist_users" "karakeep_users"] (_group: scopes);
    };

    nginx = lib.mkIf hostsSsoGate {
      locations = {
        "/oauth2/".extraConfig = lib.mkForce ''
          auth_request off;
          proxy_set_header X-Scheme https;
          proxy_set_header X-Forwarded-Proto https;
          proxy_set_header X-Auth-Request-Redirect https://${endpoint.publicDomain}$request_uri;
        '';

        "= /oauth2/auth".extraConfig = lib.mkForce ''
          auth_request off;
          proxy_set_header X-Scheme https;
          proxy_set_header X-Forwarded-Proto https;
          proxy_set_header Content-Length "";
          proxy_pass_request_body off;
        '';
      };
    };
  };

  sops.secrets = lib.mkIf hostsSsoGate {
    ${clientSecret} = {
      owner = "kanidm";
      group = "kanidm";
      mode = "0400";
    };

    netdata-oauth-cookie-secret = {
      inherit sopsFile;
      owner = "oauth2-proxy";
      group = "oauth2-proxy";
      mode = "0400";
    };
  };
}
