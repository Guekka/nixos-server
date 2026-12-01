{config, ...}: {
  services.nginxProxy.virtualHosts."files.${config.site.domain}" = {
    forceSSL = true;
    useACMEHost = config.site.domain;
    root = "/var/www/files";

    locations."/private/" = {
      basicAuthFile = config.sops.secrets.webServerPrivatePass.path;
    };
  };

  sops.secrets.webServerPrivatePass = {
    sopsFile = ./secrets.yaml;
    owner = "nginx";
    group = "nginx";
  };

  environment.persistence = {
    "/persist/backup".directories = ["/var/www/files"];
  };
}
