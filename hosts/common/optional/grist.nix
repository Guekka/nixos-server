{config, ...}: let
  dataDir = "/var/lib/grist";
  port = 8484;
  domain = "grist.${config.site.domain}";
in {
  virtualisation.oci-containers.containers.grist = {
    # No services.grist NixOS module exists yet
    image = "gristlabs/grist:1.7.19";
    autoStart = true;
    ports = ["127.0.0.1:${toString port}:${toString port}"];
    volumes = [
      "${dataDir}:/persist"
    ];
    environment = {
      TZ = config.time.timeZone;
      APP_ROOT_URL = "https://${domain}";
      # Native OIDC requires Grist's full edition and an activation key. The
      # community edition uses a trusted Nginx header, so Grist must stay behind
      # this proxy and does not provide app-native OIDC for other clients.
      GRIST_FORWARD_AUTH_HEADER = "X-Email";
    };
  };

  my.services.grist = {
    inherit port;
    proxyWebsockets = true;
    access.ssoGate = {
      allowWebAppUsers = true;
      allowedGroups = ["grist_users"];
    };
    persistence."/persist/backup".directories = [
      {
        directory = dataDir;
        user = "root";
        group = "root";
        mode = "0750";
      }
    ];
  };
}
