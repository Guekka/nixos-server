{
  imports = [../common/optional/immich.nix];

  my.nginxProxy.oidcClients.immich.secretSource = ./secrets.yaml;
}
