{
  config,
  lib,
  ...
}: let
  authDomain = "netdata.bizel.fr";
  protectedVhosts = {
    "${authDomain}" = ["web_app_users"];
    "bookmarks.bizel.fr" = ["karakeep_users"];
    "grist.bizel.fr" = ["grist_users"];
  };

  # Put each application behind the shared proxy and preserve HTTPS redirects
  # when Cloudflare terminates TLS before Nginx.
  protectVhost = domain: allowedGroups: {
    services.oauth2-proxy.nginx.virtualHosts.${domain}.allowed_groups = allowedGroups;
    services.nginx.virtualHosts.${domain}.locations."@redirectToAuth2ProxyLogin".return = lib.mkForce "307 https://${authDomain}/oauth2/start?rd=https://${domain}$request_uri";
  };
in
  lib.mkMerge [
    {
      services.oauth2-proxy = {
        enable = true;
        provider = "oidc";
        clientID = "netdata";
        clientSecretFile = config.sops.secrets.netdata-oauth-client-secret.path;
        oidcIssuerUrl = "https://auth.bizel.fr/oauth2/openid/netdata";
        redirectURL = "https://${authDomain}/oauth2/callback";
        scope = "openid email profile groups_name";
        upstream = "static://202";
        email.domains = ["*"];
        reverseProxy = true;
        trustedProxyIP = ["127.0.0.1"];
        setXauthrequest = true;

        cookie = {
          secretFile = config.sops.secrets.netdata-oauth-cookie-secret.path;
          domain = ".bizel.fr";
          name = "__Secure-oauth2_proxy";
          secure = true;
          httpOnly = true;
        };

        extraConfig = {
          oidc-groups-claim = "groups";
          skip-provider-button = true;
          whitelist-domain = builtins.attrNames protectedVhosts;
        };

        nginx.domain = authDomain;
      };

      # Pluto's Netdata uses Kanidm SSO; Horus keeps its existing Basic Auth.
      services.nginx.virtualHosts.${authDomain}.locations = {
        "^~ /".basicAuthFile = lib.mkForce null;

        # Cloudflare terminates public TLS before this Nginx instance, so keep the
        # OAuth2 redirect and scheme headers on HTTPS when the origin sees HTTP.
        "/oauth2/".extraConfig = lib.mkForce ''
          auth_request off;
          proxy_set_header X-Scheme https;
          proxy_set_header X-Forwarded-Proto https;
          proxy_set_header X-Auth-Request-Redirect https://${authDomain}$request_uri;
        '';

        "= /oauth2/auth".extraConfig = lib.mkForce ''
          auth_request off;
          proxy_set_header X-Scheme https;
          proxy_set_header X-Forwarded-Proto https;
          proxy_set_header Content-Length "";
          proxy_pass_request_body off;
        '';
      };

      sops.secrets = {
        netdata-oauth-client-secret = {
          key = "netdata-oauth-client-secret";
          sopsFile = ./oauth2-proxy-secrets.yaml;
          owner = "oauth2-proxy";
          group = "oauth2-proxy";
          mode = "0400";
        };

        kanidm-netdata-oauth-client-secret = {
          key = "netdata-oauth-client-secret";
          sopsFile = ./oauth2-proxy-secrets.yaml;
          owner = "kanidm";
          group = "kanidm";
          mode = "0400";
        };

        netdata-oauth-cookie-secret = {
          key = "netdata-oauth-cookie-secret";
          sopsFile = ./oauth2-proxy-secrets.yaml;
          owner = "oauth2-proxy";
          group = "oauth2-proxy";
          mode = "0400";
        };
      };
    }
    (lib.mkMerge (lib.mapAttrsToList protectVhost protectedVhosts))
  ]
