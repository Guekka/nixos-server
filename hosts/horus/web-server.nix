{config, ...}: {
  my.services.files = {
    subdomain = "files";
    # Public files stay public; the private path keeps its own Basic Auth.
    access.ssoGate.enable = false;
    access.mTLS.enable = false;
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
