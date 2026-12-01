{config, ...}: let
  port = 14935;
in {
  services.kavita = {
    enable = true;
    credentials.token_key = config.sops.secrets.kavita-token-key.path;
    settings = {
      Port = port;
      TokenKey = "@token_key@";
    };
  };

  sops.secrets.kavita-token-key.sopsFile = ../secrets.yaml;

  services.nginxProxy.virtualHosts."kavita.${config.site.domain}" = {
    useACMEHost = config.site.domain;
    locations."^~ /" = {
      proxyPass = "http://127.0.0.1:${toString port}";
    };
  };

  environment.persistence."/persist/backup" = {
    directories = [
      {
        directory = config.services.kavita.dataDir;
        mode = "0750";
        user = "kavita";
        group = "kavita";
      }
    ];
  };
}
