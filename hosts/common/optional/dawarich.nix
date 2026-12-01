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
    inherit port;
    location = "@proxy";
    proxyWebsockets = true;
    # The wrapper supplies the proxy headers and serves Dawarich's static assets.
    nginx = {
      root = "${config.services.dawarich.package}/public/";
      locations."/".tryFiles = "$uri @proxy";
    };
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
