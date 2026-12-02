{config, ...}: let
  ssoEndpoint = import ../sso-endpoint.nix config.site.domain;
  authDomain = ssoEndpoint.publicDomain;
in {
  services.oauth2-proxy = {
    enable = true;
    httpAddress = "http://0.0.0.0:${toString ssoEndpoint.port}";
    provider = "oidc";
    redirectURL = ssoEndpoint.redirectUrl;
    scope = "openid email profile groups_name";
    upstream = "static://202";
    email.domains = ["*"];
    reverseProxy = true;
    trustedProxyIP = ["127.0.0.1" "100.64.0.0/10"];
    setXauthrequest = true;

    cookie = {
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
      proxy = "http://127.0.0.1:${toString ssoEndpoint.port}";
    };
  };

  # Remote gate clients check sessions over Tailscale.
  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ssoEndpoint.port];
}
