{
  config,
  lib,
  ...
}: let
  ssoEndpoint = import ../sso-endpoint.nix config.site.domain;
  authDomain = ssoEndpoint.publicDomain;
  clientId = "netdata";
  client = config.my.nginxProxy.oidcClients.${clientId};
  scopes = ["email" "groups_name" "openid" "profile"];
in {
  my.nginxProxy.oidcClients.${clientId}.registration = {
    displayName = "Shared SSO";
    originLanding = "https://${authDomain}";
    originUrl = [ssoEndpoint.redirectUrl];
    scopeMaps = lib.genAttrs ["web_app_users" "paperless_admins" "grist_users" "karakeep_users" "kanidm_admin_ui_users"] (_group: scopes);
  };

  sops.secrets = {
    ${client.secretName} = {
      owner = "kanidm";
      group = "kanidm";
      mode = "0400";
    };

    netdata-oauth-cookie-secret = {
      sopsFile = client.secretSource;
      owner = "oauth2-proxy";
      group = "oauth2-proxy";
      mode = "0400";
    };
  };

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

  services.oauth2-proxy = {
    enable = true;
    clientID = clientId;
    clientSecretFile = config.sops.secrets.${client.secretName}.path;
    oidcIssuerUrl = "https://auth.${config.site.domain}/oauth2/openid/${clientId}";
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
      secretFile = config.sops.secrets.netdata-oauth-cookie-secret.path;
      domain = ".${config.site.domain}";
      name = "__Secure-oauth2_proxy";
      secure = true;
      httpOnly = true;
    };

    extraConfig = {
      code-challenge-method = "S256";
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
