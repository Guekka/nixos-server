{
  config,
  lib,
  ...
}: let
  serviceHostname = service:
    if service.hostname != null
    then service.hostname
    else "${service.subdomain}.${config.site.domain}";

  caBundle = config.my.nginxProxy.mTLS.caBundle;
  crlFile = config.my.nginxProxy.mTLS.crlFile;

  mTLSServices =
    lib.filterAttrs (
      _name: service: service.access.mTLS.enable && caBundle != null
    )
    config.my.services;

  mTLSServicesWithoutTLS =
    lib.filterAttrs (
      _name: service: !(service.tls.addSSL || service.tls.forceSSL)
    )
    mTLSServices;
in {
  options.my.nginxProxy.mTLS = {
    caBundle = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Client CA bundle for Nginx mTLS; null disables client certificate checks.";
    };

    crlFile = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Optional certificate revocation list for Nginx mTLS.";
    };

    verifyDepth = lib.mkOption {
      type = lib.types.ints.positive;
      default = 2;
      description = "Maximum client certificate chain depth.";
    };
  };

  config = {
    assertions = [
      {
        assertion = mTLSServicesWithoutTLS == {};
        message = "Nginx mTLS requires TLS for every enabled service: ${lib.concatStringsSep ", " (lib.attrNames mTLSServicesWithoutTLS)}";
      }
      {
        assertion = !(config.services.cloudflared.enable && mTLSServices != {});
        message = "Nginx mTLS cannot protect services reached through the configured Cloudflare Tunnel, which forwards HTTP to Nginx.";
      }
    ];

    services.nginx.virtualHosts =
      lib.mapAttrs' (
        _name: service:
          lib.nameValuePair (serviceHostname service) (lib.mkIf (service.access.mTLS.enable && caBundle != null) {
            extraConfig = lib.mkAfter ''
              ssl_client_certificate ${caBundle};
              ssl_verify_client on;
              ssl_verify_depth ${toString config.my.nginxProxy.mTLS.verifyDepth};
              ${lib.optionalString (crlFile != null) "ssl_crl ${crlFile};"}
            '';
          })
      )
      config.my.services;
  };
}
