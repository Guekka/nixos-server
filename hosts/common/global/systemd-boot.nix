{
  config,
  lib,
  pkgs,
  ...
}: let
  nixEnv = lib.getExe' config.nix.package "nix-env";
  olderGenerationScript = pkgs.writeShellApplication {
    name = "retain-older-nixos-generation";
    runtimeInputs = [pkgs.coreutils pkgs.gawk];
    text = ''
      set -euo pipefail

      system_profile=/nix/var/nix/profiles/system
      older_profile=/nix/var/nix/profiles/system-profiles/older
      today="$(${pkgs.coreutils}/bin/date +%F)"

      older_generation="$(${nixEnv} --list-generations -p "$system_profile" | ${pkgs.gawk}/bin/awk -v today="$today" '
        $1 ~ /^[0-9]+$/ {
          generations[++count] = $1
          dates[count] = $2
        }
        END {
          if (count < 6) {
            exit
          }

          last_candidate = count - 5
          for (i = 1; i <= last_candidate; i++) {
            if (dates[i] < today) {
              candidate = generations[i]
            }
          }

          if (candidate == "") {
            candidate = generations[last_candidate]
          }

          print candidate
        }
      ')"

      if [ -z "$older_generation" ]; then
        exit 0
      fi

      generation_link="$system_profile-$older_generation-link"
      if [ ! -e "$generation_link" ]; then
        exit 0
      fi

      target="$(readlink -f "$generation_link")"
      older_target="$(readlink -f "$older_profile" 2>/dev/null || true)"
      state_file=/var/lib/nixos-boot-generation-retention/target

      if [ "$older_target" != "$target" ]; then
        mkdir -p "$(dirname "$older_profile")"
        ${nixEnv} --profile "$older_profile" --set "$target"
        ${nixEnv} --profile "$older_profile" --delete-generations old
      fi

      installed_target="$(cat "$state_file" 2>/dev/null || true)"
      if [ "$installed_target" = "$target" ] && [ "$older_target" = "$target" ]; then
        exit 0
      fi

      /run/current-system/bin/switch-to-configuration boot
      printf '%s\n' "$target" > "$state_file"
    '';
  };
in {
  boot.loader = {
    systemd-boot.enable = true;
    # Reserve one of six entries for a generation outside the latest five.
    systemd-boot.configurationLimit = 5;
    efi.canTouchEfiVariables = true;
  };

  systemd.services.nixos-boot-generation-retention = lib.mkIf config.boot.loader.systemd-boot.enable {
    description = "Keep an older NixOS generation in the systemd-boot menu";
    after = ["local-fs.target" "nix-daemon.socket"];
    serviceConfig = {
      Type = "oneshot";
      StateDirectory = "nixos-boot-generation-retention";
      ExecStart = lib.getExe olderGenerationScript;
    };
  };

  systemd.timers.nixos-boot-generation-retention = lib.mkIf config.boot.loader.systemd-boot.enable {
    wantedBy = ["timers.target"];
    timerConfig = {
      OnBootSec = "5m";
      OnUnitActiveSec = "1d";
    };
  };
}
