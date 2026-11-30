# from <https://github.com/gvolpe/nix-config/blob/master/home/programs/hyprlock/default.nix>
{
  config,
  pkgs,
  ...
}: let
  hyprlockPackage =
    if config.myHome.nonNixos.enable
    then
      pkgs.writeShellScriptBin "hyprlock" ''
        # Use the host PAM library so the distro's service files and modules work.
        hostLdconfig=""
        for candidate in /sbin/ldconfig /usr/sbin/ldconfig /usr/bin/ldconfig; do
          if [ -x "$candidate" ]; then
            hostLdconfig="$candidate"
            break
          fi
        done
        if [ -z "$hostLdconfig" ]; then
          printf '%s\n' 'hyprlock: could not find host ldconfig' >&2
          exit 127
        fi

        pamLibrary="$(
          # Avoid Nix library overrides when reading the host cache.
          unset LD_LIBRARY_PATH LD_PRELOAD
          "$hostLdconfig" -p 2>/dev/null |
            ${pkgs.gawk}/bin/awk '$1 == "libpam.so.0" { print $NF; exit }'
        )"
        if [ -z "$pamLibrary" ]; then
          printf '%s\n' 'hyprlock: could not find host libpam.so.0 in the ldconfig cache' >&2
          exit 127
        fi

        # Keep helper libraries on the Nix ABI; host library paths can shadow Nix dependencies.
        pamDependencies="${pkgs.lib.getLib pkgs.audit}/lib/libaudit.so.1"
        pamDependencies="$pamDependencies:${pkgs.lib.getLib pkgs.libcap_ng}/lib/libcap-ng.so.0"
        export LD_PRELOAD="$pamDependencies:$pamLibrary''${LD_PRELOAD:+:$LD_PRELOAD}"
        exec ${pkgs.hyprlock}/bin/hyprlock "$@"
      ''
    else pkgs.hyprlock;
in {
  programs.hyprlock = {
    enable = true;
    package = hyprlockPackage;
    extraConfig = ''
      general {
          hide_cursor=true
      }

      background {
          monitor =
          path = screenshot

          blur_passes = 2
          blur_size = 7
          noise = 0.0117
          contrast = 0.8916
          brightness = 0.8172
          vibrancy = 0.1696
          vibrancy_darkness = 0.0
      }

      label {
          monitor =
          # take a screenshot of the screen lock
          text = Enter your password, $USER
          color = rgba(200, 200, 200, 1.0)
          font_size = 25
          font_family = Noto Sans
          rotate = 0 # degrees, counter-clockwise

          position = 0, 180
          halign = center
          valign = center
      }
    '';
  };
}
