{
  config,
  lib,
  ...
}: let
  endpoint = import ../sso-endpoint.nix config.site.domain;
in {
  config = lib.mkIf (config.services.oauth2-proxy.clientID == null) {
    my.nginxProxy.ssoGate = {
      authUrl = "http://$sso_gate_auth_host:${toString endpoint.port}/oauth2/auth";
      loginUrl = "https://${endpoint.publicDomain}/oauth2/start";
      authHost = endpoint.host;
      inherit (endpoint) resolver;
    };

    systemd.services.nginx.after = ["tailscaled.service"];
  };
}
