{
  lib,
  pkgs,
  ...
}: let
  albertRunOrFocus = pkgs.writeShellApplication {
    name = "albert-run-or-focus";
    runtimeInputs = [
      pkgs.jq
      pkgs.unstable.niri
    ];
    text = ''
      if (($# == 0)); then
        exit 0
      fi

      app="''${1##*/}"

      # Chromium PWAs share the executable but have distinct Niri app IDs.
      for arg in "$@"; do
        if [[ "$arg" == --app-id=* ]]; then
          app="crx_''${arg#--app-id=}"
          break
        fi
      done
      app_lower="''${app,,}"
      app_key="''${app_lower//[^[:alnum:]]/}"

      if [[ -z "$app_key" ]]; then
        exec "$@"
      fi

      windows="$(niri msg --json windows 2>/dev/null)" || exec "$@"

      while IFS=$'\t' read -r window_id window_pid window_app_id; do
        match=false

        if [[ "$window_pid" =~ ^[0-9]+$ && -r "/proc/$window_pid/comm" ]]; then
          window_comm=""
          IFS= read -r window_comm < "/proc/$window_pid/comm" || true
          if [[ "''${window_comm,,}" == "$app_lower" ]]; then
            match=true
          fi
        fi

        if [[ "$match" == false && -n "$window_app_id" ]]; then
          window_app_id_key="''${window_app_id,,}"
          window_app_id_key="''${window_app_id_key//[^[:alnum:]]/}"
          if [[ "$window_app_id_key" == "$app_key" || "$window_app_id_key" == *"$app_key" ]]; then
            match=true
          fi
        fi

        if [[ "$match" == true ]] && niri msg action focus-window --id "$window_id" >/dev/null 2>&1; then
          exit 0
        fi
      done < <(jq -r '.[] | [.id, (.pid // "null"), (.app_id // "")] | @tsv' <<< "$windows")

      exec "$@"
    '';
  };
in {
  # Albert's Applications plugin prepends this wrapper to desktop-entry launches.
  home.sessionVariables.ALBERT_APPLICATIONS_COMMAND_PREFIX =
    lib.getExe albertRunOrFocus;
}
