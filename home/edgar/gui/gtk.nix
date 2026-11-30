{
  config,
  pkgs,
  ...
}: {
  gtk = {
    enable = true;
    iconTheme = {
      name =
        if config.stylix.polarity == "light"
        then "Papirus-Light"
        else "Papirus";
      package = pkgs.papirus-icon-theme;
    };
  };
}
