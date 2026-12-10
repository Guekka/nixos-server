{
  imports = [
    ./optional/activitywatch.nix
    ./optional/eduroam.nix

    ./gaming
    ./global
    ./gui
  ];

  myHome.impermanence.enable = true;

  programs.firefox.profiles = {
    Google = {
      id = 1;
      path = "4qla32r6.Google";
      isDefault = false;
    };
    default = {
      id = 0;
      path = "57i9z71y.default";
      isDefault = true;
    };
  };
  stylix.targets.firefox.profileNames = [
    "Google"
    "default"
  ];

  monitors = [
    {
      name = "eDP-1";
      width = 1920;
      height = 1080;
      x = 0;
      workspace = "1";
      primary = true;
    }
  ];
}
