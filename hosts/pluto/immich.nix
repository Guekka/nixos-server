{
  imports = [../common/optional/immich.nix];

  my.services.immich.oidcSecretSource = ./secrets.yaml;
}
