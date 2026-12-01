{
  imports = [../common/optional/trek.nix];

  sops.secrets.trek-oauth-client-secret.sopsFile = ./secrets.yaml;
}
