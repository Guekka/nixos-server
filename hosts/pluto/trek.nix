{
  imports = [../common/optional/trek.nix];

  my.nginxProxy.oidcClients.trek.secretSource = ./secrets.yaml;
}
