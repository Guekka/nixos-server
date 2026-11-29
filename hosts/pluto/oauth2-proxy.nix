{
  config,
  lib,
  ...
}: let
  authDomain = "netdata.bizel.fr";
in {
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
      whitelist-domain = builtins.attrNames config.services.oauth2-proxy.nginx.virtualHosts;
    };

    nginx.domain = authDomain;
  };

  # Cloudflare terminates public TLS before this Nginx instance, so keep the
  # OAuth2 redirect and scheme headers on HTTPS when the origin sees HTTP.
  services.nginx.virtualHosts.${authDomain}.locations = {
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
