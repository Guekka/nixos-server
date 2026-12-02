{
  imports = [
    ../common/oidc-clients/paperless.nix
    ../common/optional/paperless.nix
  ];

  services.paperless = {
    enable = true;
    consumptionDir = "/shared/edgar/documents/paperless";
    consumptionDirIsPublic = true;
  };

  sops.secrets.paperless-oauth-client-secret.sopsFile = ../common/oidc-client-secrets.yaml;
  sops.secrets.paperless.sopsFile = ./secrets.yaml;
}
