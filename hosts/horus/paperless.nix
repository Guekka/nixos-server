{
  imports = [../common/optional/paperless.nix];

  services.paperless = {
    enable = true;
    consumptionDir = "/shared/edgar/documents/paperless";
    consumptionDirIsPublic = true;
  };

  sops.secrets.paperless.sopsFile = ./secrets.yaml;
}
