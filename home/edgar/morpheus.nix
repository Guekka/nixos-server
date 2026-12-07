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
  morpheusUsername = builtins.getEnv "MORPHEUS_HOME_USERNAME";
  morpheusGitName = builtins.getEnv "MORPHEUS_GIT_NAME";
  morpheusGitEmail = builtins.getEnv "MORPHEUS_GIT_EMAIL";
  morpheusAcmdToolingDir = builtins.getEnv "MORPHEUS_ACMD_TOOLING_DIR";
  requiredMorpheusValue = name: value:
    if value == ""
    then throw "Set ${name} in the local .env and evaluate with --impure"
    else value;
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
  home.username =
    requiredMorpheusValue "MORPHEUS_HOME_USERNAME" morpheusUsername;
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
      name = requiredMorpheusValue "MORPHEUS_GIT_NAME" morpheusGitName;
      email = requiredMorpheusValue "MORPHEUS_GIT_EMAIL" morpheusGitEmail;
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
    pkgs.maven
    pkgs.unstable.bruno
    pkgs.unstable.bruno-cli
    pkgs.remmina
    pkgs.git-spice
    pkgs.unstable.winboat
    pkgs.wineWow64Packages.waylandFull
    pkgs.winetricks
    pkgs.socat
    pkgs.gh
  ];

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
    ACMD_TOOLING_DIR =
      requiredMorpheusValue "MORPHEUS_ACMD_TOOLING_DIR" morpheusAcmdToolingDir;
    JAVA_HOME = "${pkgs.jdk25_headless}";
    AR_USER = requiredMorpheusValue "MORPHEUS_HOME_USERNAME" morpheusUsername;
  };
}
