{config, ...}: let
  dataDir = "/var/lib/dawarich";
  port = 51763;
  domain = "location.${config.site.domain}";
in {
  services.dawarich = {
    enable = true;
    configureNginx = false;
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
    proxyWebsockets = true;
    # Keep Dawarich's static assets and backend route behind the shared wrapper.
    nginx = {
      root = "${config.services.dawarich.package}/public/";
      locations."/".tryFiles = "$uri @proxy";
    };
    # Location upload clients use app tokens and cannot use browser SSO or mTLS.
    access.ssoGate.enable = false;
    access.mTLS.enable = false;

    persistence."/persist/backup".directories = [
      {
        directory = dataDir;
        user = "dawarich";
        group = "dawarich";
      }
    ];
  };
}
