{...}: {
  imports = [
    ../common/global
    ../common/optional/impermanence/impermanence-old.nix
    ../common/optional/beszel-agent.nix
    ./desktop.nix
    ./gaming.nix
    ./hardware-configuration.nix
    ./networking.nix
    ./power.nix
    ./workstation.nix
  ];

  sops.secrets.deimos-borgbackup-passphrase.sopsFile = ./secrets.yaml;
}
