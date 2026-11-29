{
  config,
  lib,
  ...
}: {
  services.oauth2-proxy = {
    enable = true;
    provider = "oidc";
    clientID = "netdata";
    clientSecretFile = config.sops.secrets.netdata-oauth-client-secret.path;
    oidcIssuerUrl = "https://auth.bizel.fr/oauth2/openid/netdata";
    redirectURL = "https://netdata.bizel.fr/oauth2/callback";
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
      whitelist-domain = ["netdata.bizel.fr"];
    };

    nginx = {
      domain = "netdata.bizel.fr";
      virtualHosts."netdata.bizel.fr".allowed_groups = ["web_app_users"];
    };
  };

  # Pluto's Netdata uses Kanidm SSO; Horus keeps its existing Basic Auth.
  services.nginx.virtualHosts."netdata.bizel.fr".locations."^~ /".basicAuthFile = lib.mkForce null;

  # Cloudflare terminates public TLS before this Nginx instance, so keep the
  # OAuth2 redirect and scheme headers on HTTPS when the origin sees HTTP.
  services.nginx.virtualHosts."netdata.bizel.fr".locations."/oauth2/".extraConfig = lib.mkForce ''
    auth_request off;
    proxy_set_header X-Scheme https;
    proxy_set_header X-Forwarded-Proto https;
    proxy_set_header X-Auth-Request-Redirect https://netdata.bizel.fr$request_uri;
  '';

  services.nginx.virtualHosts."netdata.bizel.fr".locations."= /oauth2/auth".extraConfig = lib.mkForce ''
    auth_request off;
    proxy_set_header X-Scheme https;
    proxy_set_header X-Forwarded-Proto https;
    proxy_set_header Content-Length "";
    proxy_pass_request_body off;
  '';

  services.nginx.virtualHosts."netdata.bizel.fr".locations."@redirectToAuth2ProxyLogin".return = lib.mkForce "307 https://netdata.bizel.fr/oauth2/start?rd=https://netdata.bizel.fr$request_uri";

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
