{
  pkgs,
  lib,
  ...
}: {
  imports = [
    ../common/global
    ../common/optional/beszel-agent.nix
    ../common/optional/bluetooth.nix
    ../common/optional/brightness.nix
    ../common/optional/docker.nix
    ../common/optional/gamescope.nix
    ../common/optional/impermanence/impermanence.nix
    ../common/optional/ledger.nix
    ../common/optional/niri.nix
    ../common/optional/obs-virtual-camera.nix
    # ../common/optional/ollama.nix
    ../common/optional/pipewire.nix
    ../common/optional/printer.nix
    ../common/optional/shutdown-schedule.nix
    ../common/optional/steam.nix
    ../common/optional/wireless.nix
    ./hardware-configuration.nix
  ];

  disko.devices.disk.main.device = "/dev/disk/by-id/nvme-WD_BLACK_SN850X_2000GB_24204D801353";

  networking = {
    hostName = "hestia";
    interfaces.enp42s0 = {
      useDHCP = true;
      wakeOnLan.enable = true;
    };
    firewall.allowedTCPPorts = [5900];
  };

  services.tailscale = {
    extraUpFlags = ["--exit-node horus" "--exit-node-allow-lan-access"];
  };

  time.timeZone = "Europe/Amsterdam";

  sops.secrets.hestia-borgbackup-passphrase.sopsFile = ./secrets.yaml;

  services.udev.packages = [
    pkgs.qmk
  ];

  environment.systemPackages = [
    pkgs.qmk
  ];

  boot = {
    kernelParams = [
      # in case of failure
      "boot.shell_on_fail"
      # see <https://lwn.net/Articles/911219/>
      "split_lock_detect=off"
    ];

    # Using very new hardware
    kernelPackages = lib.mkForce pkgs.linuxPackages_6_18;
  };
}
