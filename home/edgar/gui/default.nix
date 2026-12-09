{
  pkgs,
  lib,
  ...
}: let
  beeperWithFirefoxLinks = pkgs.writeShellApplication {
    name = "beeper-with-firefox-links";
    runtimeInputs = [pkgs.coreutils];
    text = ''
      baseConfigHome="''${BEEPER_ORIGINAL_XDG_CONFIG_HOME:-''${XDG_CONFIG_HOME:-$HOME/.config}}"
      beeperConfigHome="$baseConfigHome/beeper-link-routing"

      mkdir -p "$baseConfigHome/BeeperTexts" "$beeperConfigHome"
      ln -sfnT "$baseConfigHome/BeeperTexts" "$beeperConfigHome/BeeperTexts"

      configDirs="''${XDG_CONFIG_DIRS:-/etc/xdg}"
      export BEEPER_ORIGINAL_XDG_CONFIG_HOME="$baseConfigHome"
      export XDG_CONFIG_DIRS="$baseConfigHome:$configDirs"
      export XDG_CONFIG_HOME="$beeperConfigHome"
      export BROWSER=${lib.escapeShellArg (lib.getExe pkgs.firefox)}

      exec ${lib.getExe pkgs.unstable.beeper} "$@"
    '';
  };
in {
  imports = [
    ./calibre.nix
    ./darkman.nix
    ./dev.nix
    ./discord.nix
    ./file-manager.nix
    ./firefox.nix
    ./gtk.nix
    ./ledger.nix
    ./nextcloud-client.nix
    ./thunderbird.nix
    ./niri
    ./sops.nix
    ./vscode.nix
    ./zathura.nix
  ];

  home.sessionVariables.BEEPER_LINKS_LAUNCHER = lib.getExe beeperWithFirefoxLinks;

  wallpaper = lib.mkDefault ./background.webp;

  xdg.configFile."beeper-link-routing/mimeapps.list".text = ''
    [Default Applications]
    text/html=firefox.desktop;
    application/xhtml+xml=firefox.desktop;
    x-scheme-handler/http=firefox.desktop;
    x-scheme-handler/https=firefox.desktop;
  '';

  xdg.desktopEntries.beepertexts = {
    name = "Beeper";
    comment = "Beeper";
    exec = "${lib.getExe beeperWithFirefoxLinks} --no-sandbox %U";
    icon = "beepertexts";
    terminal = false;
    type = "Application";
    categories = ["Network"];
    mimeType = ["x-scheme-handler/beeper"];
    settings.StartupWMClass = "Beeper";
  };

  home = {
    packages = with pkgs; [
      pkgs.unstable.beeper
      chromium # for the rare occasion a website breaks on firefox
      # gram
      keepassxc
      kobo-readstat
      overskride # bluetooth manager
      pkgs.unstable.plex-desktop
      ripdrag
      qbittorrent
      sweethome3d
      vlc
      wl-clipboard
    ];
  };
  myHome.impermanence.passthrough."/persist/nobackup" = {
    directories = [
      {
        directory = ".config/BeeperTexts";
      }
    ];
  };
}
