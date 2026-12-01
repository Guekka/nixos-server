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

  ssoProviderConfigured = config.services.oauth2-proxy.clientID != null;

  serviceSsoEnabled = service:
    service.access.sso.enable && config.my.nginxProxy.sso.authUrl != null;

  serviceRemoteSsoEnabled = service:
    serviceSsoEnabled service && !ssoProviderConfigured;

  serviceLocation = service:
    if serviceSsoEnabled service && service.location == "^~ /"
    then "/"
    else service.location;

  serviceSsoGroupQuery = service: let
    groups = service.access.sso.allowedGroups;
  in
    if groups == null
    then ""
    else "?allowed_groups=${lib.concatStringsSep "," (map lib.escapeURL groups)}";

  remoteSsoProxyHeaders = ''
    auth_request_set $user $upstream_http_x_auth_request_user;
    auth_request_set $email $upstream_http_x_auth_request_email;
    auth_request_set $auth_cookie $upstream_http_set_cookie;
    proxy_set_header X-User $user;
    proxy_set_header X-Email $email;
    add_header Set-Cookie $auth_cookie;
  '';

  ssoLoginRedirect = "307 ${config.my.nginxProxy.sso.loginUrl}?rd=https://$host$request_uri";

  serviceSsoProxyHeaders = service:
    lib.concatStringsSep "\n" (
      lib.mapAttrsToList (
        name: value: ''proxy_set_header ${name} "${lib.escape ["\"" "\\"] value}";''
      )
      service.access.sso.proxyHeaders
    );

  remoteSsoVirtualHost = service:
    lib.mkIf (serviceRemoteSsoEnabled service) {
      extraConfig = lib.mkAfter ''
        ${lib.optionalString (config.my.nginxProxy.sso.resolver != null) "resolver ${config.my.nginxProxy.sso.resolver} valid=30s;"}
        ${lib.optionalString (config.my.nginxProxy.sso.authHost != null) "set $sso_auth_host ${config.my.nginxProxy.sso.authHost};"}
        auth_request /oauth2/auth;
        error_page 401 = @redirectToAuth2ProxyLogin;
      '';
      locations = {
        "= /oauth2/auth" = {
          proxyPass = "${config.my.nginxProxy.sso.authUrl}${serviceSsoGroupQuery service}";
          extraConfig = ''
            internal;
            auth_request off;
            proxy_set_header Host $host;
            proxy_set_header X-Real-IP $remote_addr;
            proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
            proxy_set_header X-Forwarded-Host $host;
            proxy_set_header X-Forwarded-Proto https;
            proxy_set_header X-Auth-Request-Redirect https://$host$request_uri;
            proxy_set_header X-Scheme https;
            proxy_set_header Cookie $http_cookie;
            proxy_set_header Content-Length "";
            proxy_pass_request_body off;
          '';
        };
        "@redirectToAuth2ProxyLogin" = {
          return = ssoLoginRedirect;
          extraConfig = "auth_request off;";
        };
      };
      locations.${serviceLocation service}.extraConfig = lib.mkAfter ''
        ${serviceHeaders service}
        ${remoteSsoProxyHeaders}
      '';
    };

  serviceRecommendedProxySettings = service:
    if service.recommendedProxySettings != null
    then service.recommendedProxySettings
    else if config.services.cloudflared.enable
    then false
    else null;

  cloudflaredProxyHeaders = ''
    proxy_set_header Host $host;
    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto https;
    proxy_set_header X-Forwarded-Host $host;
    proxy_set_header X-Forwarded-Port 443;
    proxy_set_header X-Forwarded-Server $hostname;
  '';

  serviceProxyLocationSettings = service:
    lib.optionalAttrs (serviceUpstream service != null) {
      proxyPass = lib.mkDefault (serviceUpstream service);
      proxyWebsockets = lib.mkDefault service.proxyWebsockets;
    }
    // lib.optionalAttrs (serviceRecommendedProxySettings service != null) {
      recommendedProxySettings = lib.mkForce (serviceRecommendedProxySettings service);
    }
    // lib.optionalAttrs config.services.cloudflared.enable {
      extraConfig = lib.mkAfter cloudflaredProxyHeaders;
    };

  serviceSsoExcludedLocations = service:
    lib.listToAttrs (
      map (
        location:
          lib.nameValuePair location (lib.mkMerge [
            (serviceProxyLocationSettings service)
            {
              extraConfig = lib.mkAfter ''
                auth_request off;
                proxy_set_header X-User "";
                proxy_set_header X-Email "";
                proxy_set_header Remote-User "";
              '';
            }
          ])
      )
      service.access.sso.excludedLocations
    );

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
        addSSL = lib.mkForce service.tls.addSSL;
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
            serviceUpstream service != null || serviceRecommendedProxySettings service != null
          ) {
            ${serviceLocation service} = serviceProxyLocationSettings service;
          };
      }
      (lib.mkIf (serviceSsoEnabled service) {
        locations.${serviceLocation service}.extraConfig = lib.mkAfter ''
          ${serviceHeaders service}
          ${serviceSsoProxyHeaders service}
        '';
      })
      (lib.mkIf (serviceSsoEnabled service && service.access.sso.excludedLocations != []) {
        locations = serviceSsoExcludedLocations service;
      })
      (lib.mkIf (serviceSsoEnabled service) {
        locations."@redirectToAuth2ProxyLogin".return = lib.mkForce ssoLoginRedirect;
      })
      (remoteSsoVirtualHost service)
    ];
in {
  options.my.nginxProxy.sso = {
    authUrl = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default =
        if ssoProviderConfigured
        then "${config.services.oauth2-proxy.httpAddress}/oauth2/auth"
        else null;
      description = "OAuth2 Proxy authentication endpoint used by protected app virtual hosts.";
    };

    loginUrl = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default =
        if ssoProviderConfigured
        then "https://${config.services.oauth2-proxy.nginx.domain}/oauth2/start"
        else null;
      description = "OAuth2 Proxy login URL used by protected app virtual hosts.";
    };

    authHost = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Nginx variable value for a remote OAuth2 Proxy host.";
    };

    resolver = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "DNS resolver for a remote OAuth2 Proxy host resolved at request time.";
    };
  };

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
                default = !config.services.cloudflared.enable;
                description = "Redirect HTTP requests to HTTPS.";
              };

              addSSL = lib.mkOption {
                type = lib.types.bool;
                default = config.services.cloudflared.enable;
                description = "Serve HTTPS without redirecting the local Cloudflare Tunnel origin.";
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
                description = "Require OAuth2 Proxy authentication when configured on this host.";
              };

              sso.allowedGroups = lib.mkOption {
                type = lib.types.nullOr (lib.types.listOf lib.types.str);
                default = ["web_app_users"];
                description = "Kanidm groups allowed through the SSO gate; null allows any authenticated user.";
              };

              sso.excludedLocations = lib.mkOption {
                type = lib.types.listOf lib.types.str;
                default = [];
                description = "Nginx locations that bypass proxy SSO and keep app authentication.";
              };

              sso.proxyHeaders = lib.mkOption {
                type = lib.types.attrsOf lib.types.str;
                default = {};
                description = "Headers set from trusted SSO identity on protected upstream requests.";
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
    services.oauth2-proxy.nginx.virtualHosts = lib.mkIf ssoProviderConfigured (
      lib.mapAttrs' (
        _name: service:
          lib.nameValuePair (serviceHostname service) {
            allowed_groups = service.access.sso.allowedGroups;
          }
      )
      (lib.filterAttrs (_name: service: service.access.sso.enable) config.my.services)
    );
    assertions =
      lib.mapAttrsToList (
        name: service: {
          assertion =
            (service.access.sso.excludedLocations
              == []
              || (serviceSsoEnabled service && serviceUpstream service != null))
            && (service.access.sso.proxyHeaders == {} || serviceSsoEnabled service);
          message = "Nginx SSO exceptions for ${name} require a configured SSO provider and upstream.";
        }
      )
      config.my.services;
    environment.persistence = lib.mkMerge (lib.mapAttrsToList (_name: service: service.persistence) config.my.services);
  };
}
