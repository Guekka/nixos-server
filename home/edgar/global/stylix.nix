{
  config,
  lib,
  inputs,
  pkgs,
  ...
}: {
  imports = [
    inputs.stylix.homeModules.stylix
  ];

  # Darkman runs its theme script when its service starts. Keep the base
  # profile's active theme marker so startup does not repeat specialization.
  xdg.dataFile."home-manager/specialisation".text = lib.mkDefault config.stylix.polarity;

  stylix = {
    enable = true;
    autoEnable = true;
    # useGlobalPkgs forbids nixpkgs options in home-manager
    overlays.enable = false;
    image = lib.mkIf (config ? wallpaper) config.wallpaper;
    base16Scheme = lib.mkDefault "${pkgs.base16-schemes}/share/themes/selenized-light.yaml";
    polarity = lib.mkDefault "light";

    cursor = {
      name = "Bibata-Modern-Classic";
      package = pkgs.bibata-cursors;
      size = 24;
    };

    fonts = {
      monospace = {
        name = "FiraCode Nerd Font";
        package = pkgs.nerd-fonts.fira-code;
      };
      sansSerif = {
        name = "Fira Sans";
        package = pkgs.fira;
      };
      sizes = {
        desktop = 12;
      };
    };
  };

  specialisation = {
    light.configuration = {
      # nh integration
      xdg.dataFile."home-manager/specialisation".text = "light";

      stylix.polarity = "light";
      stylix.base16Scheme = "${pkgs.base16-schemes}/share/themes/selenized-light.yaml";
    };
    dark.configuration = {
      xdg.dataFile."home-manager/specialisation".text = "dark";

      stylix.polarity = "dark";
      stylix.base16Scheme = "${pkgs.base16-schemes}/share/themes/selenized-dark.yaml";
    };
  };
}
