{
  config,
  lib,
  ...
}: let
  serviceHostname = service:
    if service.hostname != null
    then service.hostname
    else "${service.subdomain}.${config.site.domain}";

  serviceUpstream = service:
    if service.upstream != null
    then service.upstream
    else if service.port != null
    then "http://127.0.0.1:${toString service.port}"
    else null;

  serviceHeaders = service:
    lib.concatStringsSep "\n" (
      lib.mapAttrsToList (
        name: value: ''add_header ${name} "${lib.escape ["\"" "\\"] value}" always;''
      )
      service.headers
    );

  serviceVirtualHost = service:
    lib.mkMerge [
      service.nginx
      {
        forceSSL = lib.mkForce service.tls.forceSSL;
        enableACME = lib.mkForce service.tls.enableACME;
        useACMEHost = lib.mkForce (
          if service.tls.enableACME
          then null
          else service.tls.acmeHost
        );
        extraConfig = lib.mkAfter (serviceHeaders service);
        locations =
          lib.optionalAttrs (
            serviceUpstream service != null || service.recommendedProxySettings != null
          ) {
            ${service.location} =
              lib.optionalAttrs (serviceUpstream service != null) {
                proxyPass = lib.mkDefault (serviceUpstream service);
                proxyWebsockets = lib.mkDefault service.proxyWebsockets;
              }
              // lib.optionalAttrs (service.recommendedProxySettings != null) {
                recommendedProxySettings = lib.mkForce service.recommendedProxySettings;
              };
          };
      }
    ];
in {
  options.my.services = lib.mkOption {
    type = lib.types.attrsOf (lib.types.submodule ({name, ...}: {
      options = {
        subdomain = lib.mkOption {
          type = lib.types.str;
          default = name;
          description = "Subdomain used when hostname is not set.";
        };

        hostname = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "Full virtual-host name override.";
        };

        port = lib.mkOption {
          type = lib.types.nullOr lib.types.port;
          default = null;
          description = "Loopback HTTP upstream port.";
        };

        upstream = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "Full upstream URL override; takes precedence over port.";
        };

        location = lib.mkOption {
          type = lib.types.str;
          default = "^~ /";
          description = "Nginx location used for the generated upstream.";
        };

        proxyWebsockets = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Enable WebSocket proxying for the generated upstream.";
        };

        recommendedProxySettings = lib.mkOption {
          type = lib.types.nullOr lib.types.bool;
          default = null;
          description = "Override Nginx proxy headers for the selected location.";
        };

        headers = lib.mkOption {
          type = lib.types.attrsOf lib.types.str;
          default = {
            Referrer-Policy = "strict-origin-when-cross-origin";
            Strict-Transport-Security = "max-age=31536000";
            X-Content-Type-Options = "nosniff";
          };
          description = "Response headers added to the virtual host.";
        };

        tls = lib.mkOption {
          type = lib.types.submodule {
            options = {
              forceSSL = lib.mkOption {
                type = lib.types.bool;
                default = true;
                description = "Redirect HTTP requests to HTTPS.";
              };

              acmeHost = lib.mkOption {
                type = lib.types.nullOr lib.types.str;
                default = config.site.domain;
                description = "Existing ACME certificate name to use.";
              };

              enableACME = lib.mkOption {
                type = lib.types.bool;
                default = false;
                description = "Request a certificate for this virtual host.";
              };
            };
          };
          default = {};
        };

        access = lib.mkOption {
          type = lib.types.submodule {
            options = {
              sso.enable = lib.mkOption {
                type = lib.types.bool;
                default = true;
                description = "Reserved for SSO enforcement; currently has no effect.";
              };

              mTLS.enable = lib.mkOption {
                type = lib.types.bool;
                default = true;
                description = "Require a verified client certificate when a client CA bundle is configured.";
              };
            };
          };
          default = {};
        };

        nginx = lib.mkOption {
          type = lib.types.attrsOf lib.types.anything;
          default = {};
          description = "Nginx virtual-host extensions, validated by the Nginx module.";
        };

        persistence = lib.mkOption {
          type = lib.types.attrsOf lib.types.anything;
          default = {};
          description = "Entries forwarded to environment.persistence.";
        };
      };
    }));
    default = {};
    description = "Application service, proxy, access, and persistence settings.";
  };

  config = {
    services.nginx.virtualHosts =
      lib.mapAttrs' (
        _name: service: lib.nameValuePair (serviceHostname service) (serviceVirtualHost service)
      )
      config.my.services;
    environment.persistence = lib.mkMerge (lib.mapAttrsToList (_name: service: service.persistence) config.my.services);
  };
}
