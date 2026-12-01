{
  config,
  lib,
  ...
}: let
  authDomain = "netdata.${config.site.domain}";
in {
  # This is OAuth2 Proxy's OIDC client for the shared reverse-proxy SSO gate.
  services.kanidm.provision.systems.oauth2.netdata = {
    displayName = "Netdata";
    originLanding = "https://${authDomain}";
    originUrl = ["https://${authDomain}/oauth2/callback"];
    basicSecretFile = config.sops.secrets.kanidm-netdata-oauth-client-secret.path;
    scopeMaps = {
      web_app_users = ["email" "groups_name" "openid" "profile"];
      paperless_admins = ["email" "groups_name" "openid" "profile"];
      grist_users = ["email" "groups_name" "openid" "profile"];
      karakeep_users = ["email" "groups_name" "openid" "profile"];
    };
  };

  services.oauth2-proxy = {
    enable = true;
    httpAddress = "http://0.0.0.0:4180";
    provider = "oidc";
    clientID = "netdata";
    clientSecretFile = config.sops.secrets.netdata-oauth-client-secret.path;
    oidcIssuerUrl = "https://auth.${config.site.domain}/oauth2/openid/netdata";
    redirectURL = "https://${authDomain}/oauth2/callback";
    scope = "openid email profile groups_name";
    upstream = "static://202";
    email.domains = ["*"];
    reverseProxy = true;
    trustedProxyIP = ["127.0.0.1" "100.64.0.0/10"];
    setXauthrequest = true;

    cookie = {
      secretFile = config.sops.secrets.netdata-oauth-cookie-secret.path;
      domain = ".${config.site.domain}";
      name = "__Secure-oauth2_proxy";
      secure = true;
      httpOnly = true;
    };

    extraConfig = {
      oidc-groups-claim = "groups";
      skip-provider-button = true;
      whitelist-domain = [".${config.site.domain}"] ++ builtins.attrNames config.services.oauth2-proxy.nginx.virtualHosts;
    };

    nginx = {
      domain = authDomain;
      proxy = "http://127.0.0.1:4180";
    };
  };

  # Horus checks sessions over Tailscale. Keep this listener closed elsewhere.
  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [4180];

  # Cloudflare terminates public TLS before this Nginx instance.
  my.services.netdata.nginx.locations = {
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
      sopsFile = ./secrets.yaml;
      owner = "oauth2-proxy";
      group = "oauth2-proxy";
      mode = "0400";
    };

    kanidm-netdata-oauth-client-secret = {
      key = "netdata-oauth-client-secret";
      sopsFile = ./secrets.yaml;
      owner = "kanidm";
      group = "kanidm";
      mode = "0400";
    };

    netdata-oauth-cookie-secret = {
      key = "netdata-oauth-cookie-secret";
      sopsFile = ./secrets.yaml;
      owner = "oauth2-proxy";
      group = "oauth2-proxy";
      mode = "0400";
    };
  };
}
