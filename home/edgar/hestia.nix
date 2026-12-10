{
  imports = [
    ./optional/activitywatch.nix

    ./gaming
    ./global
    ./gui
  ];

  programs.firefox.profiles = {
    default = {
      id = 0;
      name = "default";
      path = "default";
      isDefault = true;
    };
    "rjtbv2ho.S" = {
      id = 4;
      name = "S";
      path = "rjtbv2ho.S";
    };
  };

  myHome.impermanence.enable = true;

  wallpaper = ./gui/background21.png;

  monitors = [
    {
      name = "DP-1";
      width = 3440;
      height = 1440;
      refreshRate = 144.0;
      x = 0;
      workspace = "1";
      primary = true;
      vrr = true;
    }
  ];
}
