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
      _name: service: service.enable && service.access.mTLS.enable && caBundle != null
    )
    config.my.services;

  mTLSServicesWithoutTLS =
    lib.filterAttrs (
      _name: service: !(service.tls.addSSL || service.tls.forceSSL)
    )
    mTLSServices;

  mTLSServicesWithExemptions =
    lib.filterAttrs (
      _name: service: service.access.mTLS.excludedLocations != []
    )
    mTLSServices;

  variableName = name: "mtls_${builtins.replaceStrings ["-" "."] ["_" "_"] name}";
  nginxVariable = name: "$" + name;

  exemptionMaps =
    lib.concatMapStringsSep "\n" (
      name: let
        service = mTLSServicesWithExemptions.${name};
        variable = variableName name;
        hostname = serviceHostname service;
        exemptEntries =
          lib.concatMapStringsSep "\n" (
            location: let
              prefix =
                if location == "/"
                then "/"
                else lib.removeSuffix "/" location;
              pathPattern =
                if prefix == "/"
                then "/"
                else "${lib.escapeRegex prefix}(?:/|$)";
            in "    \"~^${lib.escapeRegex hostname}\\|${pathPattern}\" 1;"
          )
          service.access.mTLS.excludedLocations;
      in ''
        map "$host|$uri" ${nginxVariable variable}_exempt {
          default 0;
        ${exemptEntries}
        }

        map "${nginxVariable variable}_exempt|$ssl_client_verify" ${nginxVariable variable}_reject {
          default 0;
          "0|NONE" 1;
          "~^0\\|FAILED" 1;
        }
      ''
    )
    (lib.attrNames mTLSServicesWithExemptions);
in {
  options.my.nginxProxy.mTLS = {
    caBundle = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Client CA bundle for direct Nginx HTTPS ingress; Cloudflare Tunnel requires certificate checks at the edge.";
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
    services.nginx.appendHttpConfig = lib.mkIf (mTLSServicesWithExemptions != {}) (lib.mkAfter exemptionMaps);

    assertions = [
      {
        assertion = mTLSServicesWithoutTLS == {};
        message = "Nginx mTLS requires TLS for every enabled service: ${lib.concatStringsSep ", " (lib.attrNames mTLSServicesWithoutTLS)}";
      }
      {
        assertion = !(config.services.cloudflared.enable && mTLSServices != {});
        message = "Nginx cannot verify client certificates behind Cloudflare Tunnel because the tunnel forwards HTTP. Use Cloudflare Access for edge mTLS, or use direct HTTPS ingress.";
      }
    ];

    services.nginx.virtualHosts =
      lib.mapAttrs' (
        _name: service:
          lib.nameValuePair (serviceHostname service) (lib.mkIf (service.enable && service.access.mTLS.enable && caBundle != null) {
            extraConfig = lib.mkAfter ''
              ssl_client_certificate ${caBundle};
              ssl_verify_client ${
                if service.access.mTLS.excludedLocations == []
                then "on"
                else "optional"
              };
              ssl_verify_depth ${toString config.my.nginxProxy.mTLS.verifyDepth};
              ${lib.optionalString (service.access.mTLS.excludedLocations != []) "if (${nginxVariable (variableName _name)}_reject) { return 403; }"}
              ${lib.optionalString (crlFile != null) "ssl_crl ${crlFile};"}
            '';
          })
      )
      (lib.filterAttrs (_name: service: service.enable) config.my.services);
  };
}
