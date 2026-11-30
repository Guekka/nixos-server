{
  inputs,
  config,
  lib,
  ...
}: {
  sops = {
    secrets."nix-access-tokens".sopsFile = ../secrets.yaml;

    templates."nix.conf" = {
      content = ''
        access-tokens = ${config.sops.placeholder."nix-access-tokens"}
      '';
      owner = "edgar";
      mode = "0400";
    };
  };

  nix = {
    daemonCPUSchedPolicy = "idle";
    extraOptions = "!include ${config.sops.templates."nix.conf".path}";
    settings = {
      trusted-users = ["root" "@wheel"];
      auto-optimise-store = lib.mkDefault true;
      experimental-features = ["nix-command" "flakes" "ca-derivations"];
      warn-dirty = false;
      builders-use-substitutes = true;

      substituters = [
        "https://nix-community.cachix.org"
        "https://cache.nixos-cuda.org"
      ];
      trusted-public-keys = [
        "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
        "cuda-maintainers.cachix.org-1:0dq3bujKpuEPMCX6U4WylrUDZ9JyUG0VpVZa7CNfq5E="
      ];
      flake-registry = ""; # Disable global flake registry

      use-xdg-base-directories = true;

      # Avoid disk full issues
      max-free = lib.mkDefault (3000 * 1024 * 1024);
      min-free = lib.mkDefault (512 * 1024 * 1024);
    };

    # Add each flake input as a registry
    # To make nix3 commands consistent with the flake
    registry = lib.mapAttrs (_name: v: {flake = v;}) inputs;

    # Add nixpkgs input to NIX_PATH
    # This lets nix2 commands still use <nixpkgs>
    nixPath = ["nixpkgs=${inputs.nixpkgs.outPath}"];
  };
}
