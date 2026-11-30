{lib, ...}: {
  options.site.domain = lib.mkOption {
    type = lib.types.str;
    default = "bizel.fr";
    description = "Base domain shared by NixOS and Home Manager configuration.";
  };
}
