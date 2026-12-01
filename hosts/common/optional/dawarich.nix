{config, ...}: let
  dataDir = "/var/lib/dawarich";
  port = 51763;
  domain = "location.${config.site.domain}";
in {
  services.dawarich = {
    enable = true;
    webPort = port;
    unixSocket = null;
    localDomain = domain;
    environment = {
      PHOTON_API_HOST = "photon.komoot.io";
      PHOTON_API_USE_HTTPS = "true";
      APPLICATION_PROTOCOL = "http";
    };
  };
  my.services.dawarich = {
    subdomain = "location";
    location = "@proxy";
    # Location upload clients use app tokens and cannot use browser SSO or mTLS.
    access.sso.enable = false;
    access.mTLS.enable = false;
    recommendedProxySettings = false;
    nginx.locations."@proxy" = {
      extraConfig = ''
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection $connection_upgrade;

        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;

        proxy_set_header X-Forwarded-Proto $http_x_forwarded_proto;
      '';
    };

    persistence."/persist/backup".directories = [
      {
        directory = dataDir;
        user = "dawarich";
        group = "dawarich";
      }
    ];
  };
}
