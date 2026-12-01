{
  config,
  outputs,
  ...
}: {
  imports = [outputs.nixosModules.wallabag];

  services.wallabag = {
    enable = true;
    domain = "wallabag.${config.site.domain}";
    secretPath = config.sops.secrets.wallabag-secret.path;
  };

  sops.secrets.wallabag-secret = {
    sopsFile = ./secrets.yaml;
    owner = "wallabag";
  };

  services.nginxProxy.virtualHosts."wallabag.${config.site.domain}" = {
    useACMEHost = config.site.domain;
  };

  environment.persistence."/persist/backup" = {
    directories = [
      {
        directory = "/var/lib/wallabag";
        user = "wallabag";
        group = "wallabag";
        mode = "0700";
      }
    ];
  };

  services.postgresql = {
    ensureUsers = [
      {
        name = "wallabag";
        ensureDBOwnership = true;
      }
    ];
    ensureDatabases = [
      "wallabag"
    ];
  };
}
