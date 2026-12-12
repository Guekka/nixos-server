{
  lib,
  pkgs,
  config,
  ...
}: let
  cfg = config.services.albert;
in {
  options.services.albert = {
    enable = lib.mkEnableOption "albert";
    package = lib.mkOption {
      type = lib.types.package;
      # Albert 35.2.0 uses QFileInfo without including it directly. It currently
      # builds against unstable's Qt 6.12.0, while stable Qt 6.12.1 rejects it.
      default = pkgs.unstable.albert;
      description = "Albert package to use.";
      defaultText = lib.literalExpression "pkgs.unstable.albert";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [cfg.package];
  };
}
