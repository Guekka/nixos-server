{
  config,
  pkgs,
  ...
}: {
  imports = [
    ../common/global
    ../common/optional/acme.nix
    ../common/optional/cloudflared.nix
    ../common/optional/dawarich.nix
    ../common/optional/dyndns.nix
    ../common/optional/fail2ban.nix
    ../common/optional/grist.nix
    ./immich.nix
    ../common/optional/impermanence/impermanence.nix
    ../common/optional/karakeep.nix
    ../common/optional/kavita.nix
    ../common/optional/netdata.nix
    ../common/optional/nfs.nix
    ../common/optional/nginx.nix
    ../common/optional/smtp.nix
    ../common/optional/smtp-account.nix
    ../common/optional/podman.nix
    ../common/optional/postgresql.nix
    ../common/optional/stash.nix
    ./trek.nix
    ../common/optional/trilium.nix
    ../common/optional/yamtrack.nix
    ../common/optional/sso-gate-provider.nix

    ./kanidm.nix
    ./hardware-configuration.nix
  ];

  disko.devices.disk.main.device = "scsi-0QEMU_QEMU_HARDDISK_drive-scsi0";

  services.qemuGuest.enable = true;

  networking = {
    hostName = "pluto";
    hostId = "e847bfff";
    interfaces.enp6s18.useDHCP = true;
  };

  services.ddclient.domains = ["pluto.${config.site.domain}"];

  time.timeZone = "Europe/Amsterdam";

  environment.systemPackages = with pkgs; [
    git
    vim
  ];

  sops.secrets = {
    pluto-borgbackup-passphrase.sopsFile = ./secrets.yaml;
    netdata-oauth-client-secret.sopsFile = ./secrets.yaml;
    kanidm-netdata-oauth-client-secret.sopsFile = ./secrets.yaml;
    netdata-oauth-cookie-secret.sopsFile = ./secrets.yaml;
  };
}
