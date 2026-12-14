{
  config,
  lib,
  ...
}: let
  dataDir = "/var/lib/dawarich";
  port = 51763;
  domain = "location.${config.site.domain}";
  smtp = config.services.smtp;
  smtpEnv = import ./smtp-env-template.nix {inherit config lib;};
  ingestionLocations = [
    "/api/v1/overland/"
    "/api/v1/owntracks/"
    "/api/v1/traccar/"
  ];
in {
  services.dawarich = {
    enable = true;
    configureNginx = false;
    webPort = port;
    unixSocket = null;
    localDomain = domain;
    smtp = {
      inherit (smtp) host port passwordFile;
      fromAddress = null;
      user = null;
    };
    extraEnvFiles = [config.sops.templates.dawarich-smtp-env.path];
    environment = {
      PHOTON_API_HOST = "photon.komoot.io";
      PHOTON_API_USE_HTTPS = "true";
      APPLICATION_PROTOCOL = "http";
      SMTP_SSL = lib.boolToString smtp.secure;
      SMTP_STARTTLS = lib.boolToString smtp.startTls;
    };
  };

  sops.templates.dawarich-smtp-env = {
    content = smtpEnv {
      from = "SMTP_FROM";
      username = "SMTP_USERNAME";
    };
    owner = config.services.dawarich.user;
    group = config.services.dawarich.group;
    mode = "0400";
  };

  my.services.dawarich = {
    subdomain = "location";
    inherit port;
    location = "@proxy";
    proxyWebsockets = true;
    # The wrapper supplies proxy headers and serves Dawarich's static assets.
    nginx = {
      root = "${config.services.dawarich.package}/public/";
      locations."/".tryFiles = "$uri @proxy";
    };
    # Location trackers authenticate with app tokens and cannot use browser
    # SSO or client certificates. Keep that exception to their ingestion APIs.
    access.ssoGate.excludedLocations = ingestionLocations;

    persistence."/persist/backup".directories = [
      {
        directory = dataDir;
        user = "dawarich";
        group = "dawarich";
      }
    ];
  };
}
