{
  config,
  lib,
  ...
}: let
  dataDir = "/var/lib/grist";
  port = 8484;
  domain = "grist.${config.site.domain}";
  protectVhost = import ../lib/protect-vhost.nix {inherit config lib;};
in
  lib.mkMerge [
    (protectVhost {
      inherit domain;
      allowedGroups = ["grist_users"];
    })
    {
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
          # The shared OAuth2-proxy overwrites this header after authenticating the request.
          GRIST_FORWARD_AUTH_HEADER = "X-Email";
        };
      };

      services.nginx.virtualHosts."${domain}" = {
        useACMEHost = config.site.domain;
        locations."^~ /" = {
          proxyPass = "http://localhost:${toString port}";
          proxyWebsockets = true;
        };
      };

      environment.persistence."/persist/backup".directories = [
        {
          directory = dataDir;
          user = "root";
          group = "root";
          mode = "0750";
        }
      ];
    }
  ]
