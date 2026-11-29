{
  config,
  lib,
  ...
}: let
  domain = "netdata.${config.site.domain}";
  protectVhost = import ../lib/protect-vhost.nix {inherit config lib;};
in
  lib.mkMerge [
    {
      services.netdata = {
        enable = true;
      };

      services.nginx.virtualHosts.${domain} = {
        useACMEHost = config.site.domain;
        forceSSL = true;
        locations."^~ /" = {
          proxyPass = "http://127.0.0.1:19999";
          basicAuthFile = config.sops.secrets.netdata-password.path;
        };
      };

      sops.secrets.netdata-password = {
        sopsFile = ../secrets.yaml;
        owner = "nginx";
        group = "nginx";
      };

      environment.persistence."/persist/backup" = {
        directories = [
          {
            directory = "/var/lib/netdata";
            user = "netdata";
            group = "netdata";
            mode = "0755";
          }
        ];
      };
    }
    (lib.mkIf (config.networking.hostName == "pluto") (
      lib.mkMerge [
        (protectVhost {
          inherit domain;
          allowedGroups = ["web_app_users"];
        })
        {
          # Horus keeps its existing Basic Auth; Pluto uses Kanidm SSO.
          services.nginx.virtualHosts.${domain}.locations."^~ /".basicAuthFile = lib.mkForce null;
        }
      ]
    ))
  ]
