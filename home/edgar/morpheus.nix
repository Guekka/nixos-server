{
  config,
  lib,
  pkgs,
  ...
}: let
  pingidStartup = pkgs.writeShellApplication {
    name = "pingid-startup";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.jq
      pkgs.unstable.niri
      pkgs.ydotool
    ];
    runtimeEnv = {
      PINGID_EXECUTABLE = "/wine/drive_c/Program Files (x86)/Ping Identity/PingID/PingID.exe";
      PINGID_UNLOCK_CODE_FILE = config.sops.secrets."pingid-unlock-code".path;
      PINGID_WINE = lib.getExe' pkgs.wineWow64Packages.waylandFull "wine";
    };
    text = builtins.readFile ./pingid-startup.sh;
  };
  requiredMorpheusValue = name: let
    value = builtins.getEnv name;
  in
    if value == ""
    then throw "Set ${name} in the local .env and evaluate with --impure"
    else value;
  morpheusUsername = requiredMorpheusValue "MORPHEUS_HOME_USERNAME";
  morpheusGitName = requiredMorpheusValue "MORPHEUS_GIT_NAME";
  morpheusGitEmail = requiredMorpheusValue "MORPHEUS_GIT_EMAIL";
  morpheusAcmdToolingDir = requiredMorpheusValue "MORPHEUS_ACMD_TOOLING_DIR";
  # Win@Proach needs the classic Wine build for its documented 32-bit prefix.
  winaproachWine = pkgs.winePackages.waylandFull;
  winaproachInstall = pkgs.writeShellApplication {
    name = "winaproach-install";
    runtimeInputs = [
      winaproachWine
      pkgs.coreutils
      pkgs.msitools
      pkgs.winetricks
    ];
    text = ''
      if (($# > 1)); then
        printf 'Usage: winaproach-install [Config.db path]\n' >&2
        exit 2
      fi

      xdgDataHome="''${XDG_DATA_HOME:-$HOME/.local/share}"
      xdgConfigHome="''${XDG_CONFIG_HOME:-$HOME/.config}"
      xdgCacheHome="''${XDG_CACHE_HOME:-$HOME/.cache}"
      export WINEARCH=win32
      export WINEPREFIX="$xdgDataHome/wine-winaproach"

      installer="''${WINAPROACH_MSI:-$HOME/Downloads/WinAproach_Setup.msi}"
      configDb="''${1:-''${WINAPROACH_CONFIG_DB:-$xdgConfigHome/winaproach/Config.db}}"
      appRoot="$WINEPREFIX/drive_c/Program Files/Aproach"
      appExe="$appRoot/WIN@proach/Aproach.exe"
      appReg="$appRoot/WIN@proach/Aproach.reg"
      programData="$WINEPREFIX/drive_c/ProgramData/Aproach"

      if [[ ! -f "$WINEPREFIX/system.reg" ]]; then
        wineboot --init
        wineserver -w
      fi

      runtimeMarker="$WINEPREFIX/.winaproach-vcrun2022"
      if [[ ! -f "$runtimeMarker" ]]; then
        winetricks -q vcrun2022
        touch "$runtimeMarker"
      fi

      if [[ ! -f "$appExe" ]]; then
        if [[ ! -f "$installer" ]]; then
          printf 'Win@Proach installer not found: %s\n' "$installer" >&2
          exit 1
        fi
        mkdir -p "$xdgCacheHome"
        stagingDir="$(mktemp -d "$xdgCacheHome/winaproach.XXXXXX")"
        trap 'rm -r -- "$stagingDir"' EXIT
        msiextract -C "$stagingDir" "$installer" >/dev/null

        stagedApp="$stagingDir/Program Files/Aproach"
        stagedData="$stagingDir/Aproach"
        if [[ ! -f "$stagedApp/WIN@proach/Aproach.exe" ]]; then
          printf 'Win@Proach client was not present in the MSI.\n' >&2
          exit 1
        fi

        mkdir -p "$appRoot" "$programData"
        cp -a "$stagedApp/." "$appRoot/"
        if [[ -d "$stagedData" ]]; then
          cp -an "$stagedData/." "$programData/"
        fi
      fi

      if [[ ! -f "$appExe" ]]; then
        printf 'Win@Proach was not installed at the expected path: %s\n' "$appExe" >&2
        exit 1
      fi

      if [[ -f "$appReg" ]]; then
        wine regedit /S "$appReg"
        wineserver -w
      fi

      if [[ -f "$configDb" ]]; then
        install -D -m 600 "$configDb" "$programData/Config.db"
        install -D -m 600 "$configDb" "$programData/prd/Config.db"
        printf 'Installed Win@Proach and copied Config.db. Launch it with winaproach.\n'
      else
        printf 'Installed Win@Proach. Before first launch, place Config.db at %s or run winaproach-install /path/to/Config.db.\n' "$configDb"
      fi
    '';
  };
  winaproach = pkgs.writeShellApplication {
    name = "winaproach";
    runtimeInputs = [
      winaproachWine
      pkgs.coreutils
      pkgs.libnotify
    ];
    text = ''
      fail() {
        printf 'winaproach: %s\n' "$*" >&2
        notify-send --app-name='WIN@proach' "$*" 2>/dev/null || true
        exit 1
      }

      xdgDataHome="''${XDG_DATA_HOME:-$HOME/.local/share}"
      xdgConfigHome="''${XDG_CONFIG_HOME:-$HOME/.config}"
      export WINEARCH=win32
      export WINEPREFIX="$xdgDataHome/wine-winaproach"

      appExe="$WINEPREFIX/drive_c/Program Files/Aproach/WIN@proach/Aproach.exe"
      configDb="''${WINAPROACH_CONFIG_DB:-$xdgConfigHome/winaproach/Config.db}"
      programData="$WINEPREFIX/drive_c/ProgramData/Aproach"

      if [[ ! -f "$appExe" ]]; then
        fail 'Win@Proach is not installed. Run winaproach-install first.'
      fi

      if [[ ! -f "$programData/Config.db" || ! -f "$programData/prd/Config.db" ]]; then
        if [[ ! -f "$configDb" ]]; then
          fail "Config.db is missing. Place it at $configDb or run winaproach-install /path/to/Config.db."
        fi
        install -D -m 600 "$configDb" "$programData/Config.db"
        install -D -m 600 "$configDb" "$programData/prd/Config.db"
      fi

      cd "$programData/prd"
      exec wine 'C:\Program Files\Aproach\WIN@proach\Aproach.exe' "$@"
    '';
  };
in {
  imports = [
    ./morpheus-sops.nix
    ./optional/tailscale.nix
    ./global

    ./gui
  ];

  sops = {
    secrets."nix-access-tokens".sopsFile = ../../hosts/common/secrets.yaml;

    templates."nix.conf".content = ''
      access-tokens = ${config.sops.placeholder."nix-access-tokens"}
    '';
  };

  nix.extraOptions = "!include ${config.sops.templates."nix.conf".path}";
  programs.niri.settings = with config.lib.niri.actions; {
    binds = {
      "Mod+Alt+P".action = focus-workspace "pingid";
      "Mod+Tab".action = focus-workspace-previous;
    };

    window-rules = [
      {
        matches = [{title = "PingID";}];
        open-on-workspace = "pingid";
        open-focused = false;
      }
    ];

    workspaces.pingid = {};

    spawn-at-startup = [
      {
        command = [
          (lib.getExe pingidStartup)
        ];
      }
    ];
  };

  # Read private host settings from the ignored local .env during impure evaluation.
  home.username = morpheusUsername;
  myHome.nonNixos.enable = true;
  myHome.impermanence.enable = false;

  programs.firefox = {
    configPath = ".config/mozilla/firefox";
    profiles = {
      default = {
        id = 1;
        path = "pw0bxc7h.default";
        isDefault = true;
      };
      default-release = {
        id = 0;
        path = "3olwdi2k.default-release";
        isDefault = false;
      };
    };
  };
  stylix.targets.firefox.profileNames = [
    "default"
    "default-release"
  ];
  myHome.impermanence.passthrough."/persist/backup".directories = [
    ".config/mozilla/firefox"
  ];

  programs.git.settings = {
    user = lib.mkForce {
      name = morpheusGitName;
      email = morpheusGitEmail;
    };
  };

  programs.ssh = {
    enable = true;
    settings."github.com" = {
      HostName = "ssh.github.com";
      Port = 443;
      User = "git";
    };
  };

  wallpaper = ./gui/background21.png;

  home.packages = [
    pkgs.xdg-utils
    pkgs.maven
    pkgs.unstable.bruno
    pkgs.unstable.bruno-cli
    pkgs.remmina
    pkgs.git-spice
    pkgs.unstable.winboat
    winaproach
    winaproachInstall
    pkgs.wineWow64Packages.waylandFull
    pkgs.winetricks
    pkgs.socat
    pkgs.gh
  ];

  xdg.desktopEntries.winaproach = {
    name = "WIN@proach";
    comment = "Aproach client";
    exec = lib.getExe winaproach;
    terminal = false;
    type = "Application";
    categories = ["Office"];
  };

  monitors = [
    {
      name = "eDP-1";
      width = 2560;
      height = 1600;
      refreshRate = 120.0;
      scale = 1.25;
      x = 0;
      workspace = "1";
      primary = true;
      vrr = true;
    }
  ];

  home.sessionVariables = {
    ACMD_TOOLING_DIR = morpheusAcmdToolingDir;
    BROWSER = lib.mkForce "/opt/google/chrome/google-chrome";
    JAVA_HOME = "${pkgs.jdk25_headless}";
    AR_USER = morpheusUsername;
  };

  xdg.desktopEntries.google-chrome = {
    name = "Google Chrome";
    genericName = "Web Browser";
    exec = "/opt/google/chrome/google-chrome %U";
    icon = "/opt/google/chrome/product_logo_48.png";
    terminal = false;
    type = "Application";
    categories = ["Network" "WebBrowser"];
    mimeType = [
      "text/html"
      "application/xhtml+xml"
      "x-scheme-handler/http"
      "x-scheme-handler/https"
    ];
  };

  xdg.mimeApps.defaultApplications = {
    "default-web-browser" = lib.mkForce ["google-chrome.desktop"];
    "text/html" = lib.mkForce ["google-chrome.desktop"];
    "x-scheme-handler/http" = lib.mkForce ["google-chrome.desktop"];
    "x-scheme-handler/https" = lib.mkForce ["google-chrome.desktop"];
  };
}
