{
  config,
  pkgs,
  ...
}: {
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

  # Reach oauth2-proxy on Pluto over Tailscale for auth subrequests. The resolver
  # resolves Pluto's MagicDNS name at request time; browser login redirects use
  # the public Netdata URL. Horus keeps auth checks on the tailnet path.
  my.nginxProxy.ssoGate = {
    authUrl = "http://$sso_gate_auth_host:4180/oauth2/auth";
    loginUrl = "https://netdata.${config.site.domain}/oauth2/start";
    authHost = "pluto";
    resolver = "100.100.100.100";
  };

  # Horus has direct HTTPS ingress, so Nginx can verify user client certificates.
  my.nginxProxy.mTLS.caBundle = "${../../certs/mtls-client-ca.pem}";

  # Order Nginx after Tailscale so the tailnet DNS resolver is ready when SSO
  # auth subrequests begin.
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
