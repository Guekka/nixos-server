{
  imports = [../../common/optional/paperless.nix];

  sops.secrets.paperless-oauth-client-secret.sopsFile = ../secrets.yaml;
}
