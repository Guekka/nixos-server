{
  imports = [../../common/optional/actualbudget.nix];

  sops.secrets.actualbudget-oauth-client-secret.sopsFile = ../secrets.yaml;
}
