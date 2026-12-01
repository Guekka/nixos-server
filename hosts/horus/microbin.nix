{config, ...}: {
  services.microbin = {
    enable = true;
    passwordFile = config.sops.secrets.microbin-admin.path;
    settings = {
      MICROBIN_PORT = 9345;
      MICROBIN_ENABLE_BURN_AFTER = true;
      MICROBIN_QR = true;
      MICROBIN_PUBLIC_PATH = "https://sp.${config.site.domain}";
      MICROBIN_EDITABLE = true;
      MICROBIN_PRIVATE = true;
      MICROBIN_WIDE = true;
    };
  };

  sops.secrets.microbin-admin.sopsFile = ./secrets.yaml;

  services.nginxProxy.virtualHosts."sp.${config.site.domain}" = {
    useACMEHost = config.site.domain;
    forceSSL = true;
    locations."^~ /" = {
      proxyPass = "http://127.0.0.1:9345";
    };
  };

  environment.persistence."/persist/backup" = {
    directories = [
      {
        directory = "/var/lib/private/microbin";
        mode = "0700";
        user = "microbin";
        group = "microbin";
      }
    ];
  };
}
