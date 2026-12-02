{
  imports = [../common/optional/trek.nix];

  my.services.trek.oidcSecretSource = ./secrets.yaml;
}
