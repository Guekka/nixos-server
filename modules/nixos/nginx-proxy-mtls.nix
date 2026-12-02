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

  mTLSRequired = lib.filterAttrs (_name: service: service.enable && service.access.mTLS.enable) config.my.services;

  edgeServices = lib.filterAttrs (_name: service: service.enable && service.access.mTLS.cloudflareAccess) config.my.services;
  mTLSServices = lib.filterAttrs (_name: service: !service.access.mTLS.cloudflareAccess) mTLSRequired;

  mTLSServicesWithExemptions =
    lib.filterAttrs (
      _name: service: service.access.mTLS.excludedLocations != []
    )
    mTLSServices;

  variableName = name: "mtls_${builtins.replaceStrings ["-" "."] ["_" "_"] name}";
  nginxVariable = name: "$" + name;

  # TLS negotiates client certificates before Nginx knows the request path.
  # Vhosts with exemptions request a certificate optionally, then reject
  # requests without a verified certificate on non-exempt paths.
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
      default = "${../../certs/mtls-client-ca.pem}";
      description = "Client CA bundle for direct Nginx HTTPS ingress.";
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

    assertions =
      lib.mapAttrsToList (name: service: {
        assertion = !service.cloudflare && caBundle != null;
        message = "mTLS for ${name} requires direct HTTPS with HTTP redirected and a client CA bundle, or a declared Cloudflare Access policy.";
      })
      mTLSServices
      ++ lib.mapAttrsToList (name: service: {
        assertion = service.cloudflare && service.access.mTLS.enable;
        message = "Cloudflare Access mTLS for ${name} requires an enabled tunnel, mTLS enabled, and a loopback HTTP origin without TLS or ACME.";
      })
      edgeServices;

    services.nginx.virtualHosts = lib.mkMerge [
      (lib.mapAttrs' (_name: service:
        lib.nameValuePair (serviceHostname service) {
          listen = lib.mkForce [
            {
              addr = "127.0.0.1";
              port = 80;
            }
            {
              addr = "[::1]";
              port = 80;
            }
          ];
        })
      edgeServices)
      (
        lib.mapAttrs' (
          _name: service:
            lib.nameValuePair (serviceHostname service) (lib.mkIf (caBundle != null) {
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
        mTLSServices
      )
    ];
  };
}
