{
  pkgs,
  lib,
  ...
}: {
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

  wallpaper = lib.mkDefault ./background.webp;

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
