{config, ...}: let
  host = "localhost:45852";
in {
  services.miniflux = {
    enable = true;
    config = {
      LISTEN_ADDR = host;
    };
    adminCredentialsFile = config.sops.secrets.minifluxEnv.path;
  };

  my.services.rss = {
    upstream = "http://${host}";
    # RSS readers fetch feeds outside browser SSO; no client certificates exist.
    access.ssoGate.enable = false;
    access.mTLS.enable = false;
    persistence."/persist/backup".directories = [
      {
        directory = "/var/lib/private/miniflux";
        mode = "0750";
        user = "miniflux";
        group = "miniflux";
      }
    ];
  };

  users.users.miniflux = {
    isSystemUser = true;
    group = "miniflux";
  };

  users.groups.miniflux = {};

  sops.secrets.minifluxEnv = {
    sopsFile = ./secrets.yaml;
  };
}
