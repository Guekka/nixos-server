{
  imports = [
    ../common/oidc-clients/actualbudget.nix
    ../common/optional/actualbudget.nix
  ];

  my.services.actualbudget.enable = true;

  sops.secrets.actualbudget-oauth-client-secret.sopsFile = ../common/oidc-client-secrets.yaml;
}
