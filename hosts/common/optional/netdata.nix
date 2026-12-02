{
  config,
  lib,
  ...
}: let
  sopsFile = config.my.netdata.ssoGate.secretSource;
  endpoint = import ../sso-endpoint.nix config.site.domain;
  clientId = "netdata";
  scopes = ["email" "groups_name" "openid" "profile"];
in {
  options.my.netdata.ssoGate.secretSource = lib.mkOption {
    type = lib.types.nullOr lib.types.path;
    default = null;
    description = "SOPS YAML file for the Netdata OAuth2 client and session cookie. Set only where Netdata hosts the SSO gate.";
  };

  config = lib.mkMerge [
    {
      services.netdata.enable = true;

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
      };
    }
    (lib.mkIf (sopsFile != null) {
      services.oauth2-proxy = {
        clientID = clientId;
        clientSecretFile = config.sops.secrets.netdata-oauth-client-secret.path;
        oidcIssuerUrl = "https://auth.${config.site.domain}/oauth2/openid/${clientId}";
        cookie.secretFile = config.sops.secrets.netdata-oauth-cookie-secret.path;
      };

      my.services.netdata = {
        oidc = {
          displayName = "Netdata";
          originLanding = "https://${endpoint.publicDomain}";
          originUrl = [endpoint.redirectUrl];
          basicSecretFile = config.sops.secrets.kanidm-netdata-oauth-client-secret.path;
          scopeMaps = lib.genAttrs ["web_app_users" "paperless_admins" "grist_users" "karakeep_users"] (_group: scopes);
        };

        nginx.locations = {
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

      sops.secrets = {
        netdata-oauth-client-secret = {
          inherit sopsFile;
          key = "netdata-oauth-client-secret";
          owner = "oauth2-proxy";
          group = "oauth2-proxy";
          mode = "0400";
        };

        kanidm-netdata-oauth-client-secret = {
          inherit sopsFile;
          key = "netdata-oauth-client-secret";
          owner = "kanidm";
          group = "kanidm";
          mode = "0400";
        };

        netdata-oauth-cookie-secret = {
          inherit sopsFile;
          key = "netdata-oauth-cookie-secret";
          owner = "oauth2-proxy";
          group = "oauth2-proxy";
          mode = "0400";
        };
      };
    })
  ];
}
