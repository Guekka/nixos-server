{config, ...}: {
  my.services.files = {
    subdomain = "files";
    nginx = {
      root = "/var/www/files";
      locations."/private/".basicAuthFile = config.sops.secrets.webServerPrivatePass.path;
    };
    persistence."/persist/backup".directories = ["/var/www/files"];
  };

  sops.secrets.webServerPrivatePass = {
    sopsFile = ./secrets.yaml;
    owner = "nginx";
    group = "nginx";
  };
}
