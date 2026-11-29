{
  config,
  lib,
  pkgs,
  ...
}: let
  waylandCommands = import ../commands.nix {inherit config lib pkgs;};

  cliphist-rofi-img = pkgs.writeShellScript "cliphist-rofi-img" ''
    tmp_dir="/tmp/cliphist"
    # Keep decoded previews in /tmp so repeat launches can reuse them.

    if [[ -n "$1" ]]; then
        cliphist decode <<<"$1" | wl-copy
        exit
    fi

    mkdir -p "$tmp_dir"

    read -r -d \'\' prog <<EOF
    /^[0-9]+\s<meta http-equiv=/ { next }
    match(\$0, /^([0-9]+)\s(\[\[\s)?binary.*(jpg|jpeg|png|bmp)/, grp) {
        path = "$tmp_dir/"grp[1]"."grp[3]
        if (system("test -s " path) != 0)
            system("echo " grp[1] "\\\\\t | cliphist decode >" path)
        print \$0"\0icon\x1f"path
        next
    }
    1
    EOF
    cliphist list | gawk "$prog"
  '';
in {
  programs.rofi = {
    enable = true;
    plugins = [
      pkgs.rofi-calc
    ];
    inherit (waylandCommands) terminal;
    extraConfig = let
      baseModes = "drun,filebrowser,ssh,clipboard:${cliphist-rofi-img}";
    in {
      modi = "${baseModes},calc,combi";
      combi-modi = "${baseModes}";
      show-icons = true;
      display-drun = "🔍 Apps";
      display-run = "🔧 Run";
      display-filebrowser = "📂 Files";
      display-ssh = "🔑 SSH";
      display-ollama = "🧠 Ollama";
      display-vscode-recent = "📂 VSCode Recent";
      display-clipboard = "󰅍 Clipboard";
      dpi = 1;
    };
    theme = let
      inherit (config.lib.formats.rasi) mkLiteral;
    in {
      window = {
        width = mkLiteral "52%";
        border = 1;
        border-radius = mkLiteral "14px";
        padding = mkLiteral "12px";
      };
      listview = {
        lines = 9;
        columns = 1;
        spacing = mkLiteral "6px";
      };
      element = {
        padding = mkLiteral "8px";
        border-radius = mkLiteral "8px";
      };
    };
  };
}
