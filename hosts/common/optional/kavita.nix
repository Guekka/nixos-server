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

  my.services.kavita = {
    inherit port;
    # Reader clients use Kavita's API; proxy SSO and mTLS would block them.
    access.ssoGate.enable = false;
    access.mTLS.enable = false;
    persistence."/persist/backup".directories = [
      {
        directory = config.services.kavita.dataDir;
        mode = "0750";
        user = "kavita";
        group = "kavita";
      }
    ];
  };
}
