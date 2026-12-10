{...}: {
  imports = [../common/optional/steam.nix];

  hardware.steam-hardware.enable = true;

  programs.gamescope.enable = true;
}
