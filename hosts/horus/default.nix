{
  config,
  pkgs,
  ...
}: let
  ssoEndpoint = import ../common/sso-endpoint.nix config.site.domain;
in {
  imports = [
    ../common/global
    ../common/optional/impermanence/impermanence-disko-horus.nix
    ../common/optional/podman.nix
    ../common/optional/postgresql.nix
    ../common/optional/acme.nix
    ../common/optional/fail2ban.nix
    ../common/optional/netdata.nix
    ../common/optional/nfs.nix
    ../common/optional/nginx.nix
    ../common/optional/smtp.nix
    ../common/optional/smtp-account.nix
    ./actualbudget.nix
    ./calibre-server.nix
    ./grocy.nix
    ./hardware-configuration.nix
    # ./headscale.nix
    ./hedgedoc.nix
    ./microbin.nix
    ./nextcloud.nix
    ./paperless.nix
    ./plausible.nix
    ./rss.nix
    ./tandoor.nix
    #./wallabag.nix
    ./web-server.nix
    ./wiki-js.nix
  ];

  # Horus sends SSO auth checks to oauth2-proxy on Pluto over Tailscale.
  # Browsers sign in through oauth2-proxy's public Netdata URL.
  my.nginxProxy.ssoGate = {
    authUrl = "http://$sso_gate_auth_host:${toString ssoEndpoint.port}/oauth2/auth";
    loginUrl = "https://${ssoEndpoint.publicDomain}/oauth2/start";
    authHost = ssoEndpoint.host;
    inherit (ssoEndpoint) resolver;
  };

  # Horus has direct HTTPS ingress, so Nginx can verify user client certificates.
  my.nginxProxy.mTLS.caBundle = "${../../certs/mtls-client-ca.pem}";

  # Nginx resolves the variable upstream through Tailscale DNS at request time.
  # Start it after tailscaled so the resolver is available for auth checks.
  systemd.services.nginx.after = ["tailscaled.service"];

  networking = {
    hostName = "horus";
    interfaces.enp6s18.useDHCP = true;
  };

  time.timeZone = "Europe/Amsterdam";

  environment.systemPackages = with pkgs; [
    git
    vim
  ];

  sops.secrets.horus-borgbackup-passphrase.sopsFile = ./secrets.yaml;

  services.borgmatic.configurations.default.source_directories = ["/shared"];
  systemd.services.borgmatic.unitConfig.RequiresMountsFor = ["/shared"];

  # TODO: investigate if this necessary
  nixpkgs.config.allowBroken = true;
}
