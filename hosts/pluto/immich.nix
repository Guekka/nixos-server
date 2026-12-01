{
  imports = [../common/optional/immich.nix];

  sops.secrets.immich-oauth-client-secret.sopsFile = ./secrets.yaml;
}
