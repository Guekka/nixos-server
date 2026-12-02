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

  ssoGateProviderConfigured = config.services.oauth2-proxy.clientID != null;

  serviceSsoGateEnabled = service:
    service.access.ssoGate.enable && config.my.nginxProxy.ssoGate.authUrl != null;

  serviceSsoGateAllowedGroups = service:
    if service.access.ssoGate.allowedGroups == null
    then null
    else
      lib.unique (
        lib.optionals service.access.ssoGate.allowWebAppUsers ["web_app_users"]
        ++ service.access.ssoGate.allowedGroups
      );

  # With a local OAuth2 Proxy, its Nginx module installs the auth locations.
  # Otherwise the wrapper forwards auth subrequests to the configured endpoint.
  serviceRemoteSsoGateEnabled = service:
    serviceSsoGateEnabled service && !ssoGateProviderConfigured;

  serviceLocation = service:
    if serviceSsoGateEnabled service && service.location == "^~ /"
    then "/"
    else service.location;

  serviceSsoGateGroupQuery = service: let
    groups = serviceSsoGateAllowedGroups service;
  in
    if groups == null
    then ""
    else "?allowed_groups=${lib.concatStringsSep "," (map lib.escapeURL groups)}";

  remoteSsoGateProxyHeaders = ''
    auth_request_set $user $upstream_http_x_auth_request_user;
    auth_request_set $email $upstream_http_x_auth_request_email;
    auth_request_set $auth_cookie $upstream_http_set_cookie;
    proxy_set_header X-User $user;
    proxy_set_header X-Email $email;
    add_header Set-Cookie $auth_cookie;
  '';

  ssoGateLoginRedirect = "307 ${config.my.nginxProxy.ssoGate.loginUrl}?rd=https://$host$request_uri";

  serviceSsoGateProxyHeaders = service:
    lib.concatStringsSep "\n" (
      lib.mapAttrsToList (
        name: value: ''proxy_set_header ${name} "${lib.escape ["\"" "\\"] value}";''
      )
      service.access.ssoGate.proxyHeaders
    );

  remoteSsoGateVirtualHost = service:
    lib.mkIf (serviceRemoteSsoGateEnabled service) {
      extraConfig = lib.mkAfter ''
        ${lib.optionalString (config.my.nginxProxy.ssoGate.resolver != null) "resolver ${config.my.nginxProxy.ssoGate.resolver} valid=30s;"}
        ${lib.optionalString (config.my.nginxProxy.ssoGate.authHost != null) "set $sso_gate_auth_host ${config.my.nginxProxy.ssoGate.authHost};"}
        auth_request /oauth2/auth;
        error_page 401 = @redirectToSsoGateLogin;
      '';
      locations = {
        "= /oauth2/auth" = {
          proxyPass = "${config.my.nginxProxy.ssoGate.authUrl}${serviceSsoGateGroupQuery service}";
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
        "@redirectToSsoGateLogin" = {
          return = ssoGateLoginRedirect;
          extraConfig = "auth_request off;";
        };
      };
      locations.${serviceLocation service}.extraConfig = lib.mkAfter ''
        ${serviceHeaders service}
        ${remoteSsoGateProxyHeaders}
        ${serviceSsoGateProxyHeaders service}
      '';
    };

  serviceRecommendedProxySettings = service:
    if service.recommendedProxySettings != null
    then service.recommendedProxySettings
    else if service.cloudflare
    then false
    else null;

  # The tunnel connects to Nginx over HTTP, but apps must see the public HTTPS
  # origin when generating redirects and cookies.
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
    // lib.optionalAttrs service.cloudflare {
      extraConfig = lib.mkAfter cloudflaredProxyHeaders;
    };

  serviceSsoGateExcludedLocations = service:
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
      service.access.ssoGate.excludedLocations
    );

  serviceMtlSExcludedLocations = service:
    lib.listToAttrs (
      map (
        location:
          lib.nameValuePair location (serviceProxyLocationSettings service)
      )
      service.access.mTLS.excludedLocations
    );

  serviceHeaders = service:
    lib.concatStringsSep "\n" (
      lib.mapAttrsToList (
        name: value: ''add_header ${name} "${lib.escape ["\"" "\\"] value}" always;''
      )
      service.headers
    );

  # Keep these as Nix module definitions so snippets and locations compose with
  # app-supplied settings rather than replacing them with a shallow merge.
  serviceVirtualHost = service:
    lib.mkMerge [
      service.nginx
      {
        # Tunnel origins must not redirect to HTTPS. For Access mTLS, the edge
        # verifies the certificate and the wrapper exposes only loopback HTTP.
        addSSL = lib.mkForce (service.cloudflare && !service.access.mTLS.cloudflareAccess);
        forceSSL = lib.mkForce (!service.cloudflare);
        enableACME = lib.mkForce false;
        useACMEHost = lib.mkForce (
          if service.access.mTLS.cloudflareAccess
          then null
          else config.site.domain
        );
        extraConfig = lib.mkAfter (serviceHeaders service);
        locations =
          lib.optionalAttrs (
            serviceUpstream service != null || serviceRecommendedProxySettings service != null
          ) {
            ${serviceLocation service} = serviceProxyLocationSettings service;
          };
      }
      (lib.mkIf (serviceSsoGateEnabled service && ssoGateProviderConfigured) {
        locations.${serviceLocation service}.extraConfig = lib.mkAfter ''
          ${serviceHeaders service}
          ${serviceSsoGateProxyHeaders service}
        '';
      })
      (lib.mkIf (serviceSsoGateEnabled service && ssoGateProviderConfigured && serviceLocation service != "/") {
        # NixOS's OAuth2 Proxy Nginx integration adds Set-Cookie at "/" even
        # when this app proxies through a custom location.
        locations."/".extraConfig = lib.mkAfter (serviceHeaders service);
      })
      (lib.mkIf (serviceSsoGateEnabled service && service.access.ssoGate.excludedLocations != []) {
        locations = serviceSsoGateExcludedLocations service;
      })
      (lib.mkIf (service.enable && service.access.mTLS.excludedLocations != []) {
        locations = serviceMtlSExcludedLocations service;
      })
      (lib.mkIf (serviceSsoGateEnabled service) {
        locations."@redirectToSsoGateLogin".return = lib.mkForce ssoGateLoginRedirect;
      })
      (remoteSsoGateVirtualHost service)
    ];

  servicePersistence = service:
    lib.mapAttrs (
      _target: settings:
        if builtins.isAttrs settings && settings ? directories
        then
          settings
          // {
            directories =
              map (
                directory:
                  if builtins.isAttrs directory
                  then let
                    user = directory.user or service.user;
                    group = directory.group or user;
                  in
                    directory
                    // lib.optionalAttrs (user != null) {inherit user;}
                    // lib.optionalAttrs (group != null) {inherit group;}
                  else directory
              )
              settings.directories;
          }
        else settings
    )
    service.persistence;

  serviceOidcClients =
    lib.filterAttrs (_name: service: service.oidc != null) config.my.services;

  serviceOidcSecretSources =
    lib.filterAttrs (_name: service: service.oidcSecretSource != null) config.my.services;

  oidcClients = config.my.nginxProxy.oidcClients;
  # Explicit provider registrations take precedence over local app settings and
  # can exist even when the app is not installed on this host.
  oidcRegistrations =
    lib.mapAttrs (_clientId: service: service.oidc) serviceOidcClients
    // lib.mapAttrs (_clientId: client: client.registration) (
      lib.filterAttrs (_clientId: client: client.registration != null) oidcClients
    );
  oidcSecrets = lib.filterAttrs (_clientId: client: client.secretSource != null) oidcClients;

  serviceSsoGroups =
    lib.concatMap (
      service:
        lib.optionals (serviceSsoGateAllowedGroups service != null)
        (serviceSsoGateAllowedGroups service)
    )
    (lib.attrValues config.my.services);

  serviceOidcClientUsers = lib.unique (
    lib.mapAttrsToList (_name: service: service.user) (
      lib.filterAttrs (
        _name: service: service.enable && service.oidc != null && service.user != null
      )
      config.my.services
    )
  );

  oidcScopeGroups =
    lib.concatMap (
      client: lib.attrNames (client.scopeMaps or {})
    )
    (lib.attrValues config.services.kanidm.provision.systems.oauth2);

  kanidmProvisionGroups = lib.unique (serviceSsoGroups ++ oidcScopeGroups);
in {
  options.my.nginxProxy.oidcClients = lib.mkOption {
    type = lib.types.attrsOf (lib.types.submodule ({name, ...}: {
      options = {
        registration = lib.mkOption {
          type = lib.types.nullOr (lib.types.attrsOf lib.types.anything);
          default = null;
          description = "Explicit Kanidm client settings. When unset, use the matching local app's OIDC settings, if any.";
        };

        secretSource = lib.mkOption {
          type = lib.types.nullOr lib.types.path;
          default = null;
          description = "SOPS YAML file with the client secret under <client-id>-oauth-client-secret.";
        };

        secretName = lib.mkOption {
          type = lib.types.str;
          readOnly = true;
          default = "${name}-oauth-client-secret";
          description = "Conventional SOPS secret name for this client.";
        };
      };
    }));
    default = {};
    description = "OIDC registrations and optional SOPS secret sources, keyed by client ID.";
  };

  options.my.nginxProxy.ssoGate = {
    authUrl = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default =
        if ssoGateProviderConfigured
        then "${config.services.oauth2-proxy.httpAddress}/oauth2/auth"
        else null;
      description = "OAuth2 Proxy authentication endpoint for reverse-proxy SSO gates.";
    };

    loginUrl = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default =
        if ssoGateProviderConfigured
        then "https://${config.services.oauth2-proxy.nginx.domain}/oauth2/start"
        else null;
      description = "OAuth2 Proxy login URL for reverse-proxy SSO gates.";
    };

    authHost = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Remote OAuth2 Proxy host used by the reverse-proxy SSO gate.";
    };

    resolver = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "DNS resolver for a remote OAuth2 Proxy host resolved at request time.";
    };
  };

  options.my.services = lib.mkOption {
    type = lib.types.attrsOf (lib.types.submodule ({name, ...} @ serviceArgs: let
      serviceConfig = serviceArgs.config;
    in {
      options = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Create this app's Nginx ingress and persistence entries.";
        };

        user = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "System user for this app; used as the default persistence owner and added to oidc-clients when native OIDC is configured.";
        };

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

        cloudflare = lib.mkOption {
          type = lib.types.bool;
          default = config.services.cloudflared.enable;
          description = "Serve this app via the host's Cloudflare Tunnel. Keep the loopback HTTP origin available without redirecting it to HTTPS; otherwise redirect HTTP to HTTPS at Nginx.";
        };

        access = lib.mkOption {
          type = lib.types.submodule {
            options = {
              ssoGate.enable = lib.mkOption {
                type = lib.types.bool;
                default = true;
                description = "Require OAuth2 Proxy authentication at the reverse proxy; this does not configure native app OIDC.";
              };

              ssoGate.allowedGroups = lib.mkOption {
                type = lib.types.nullOr (lib.types.listOf lib.types.str);
                default = [];
                description = "App-specific Kanidm groups allowed through the reverse-proxy SSO gate; null allows any authenticated user.";
              };

              ssoGate.allowWebAppUsers = lib.mkOption {
                type = lib.types.bool;
                default = true;
                description = "Also allow members of the web_app_users group through the reverse-proxy SSO gate.";
              };

              ssoGate.excludedLocations = lib.mkOption {
                type = lib.types.listOf lib.types.str;
                default = [];
                description = "Nginx locations that bypass the SSO gate and keep app authentication.";
              };

              ssoGate.proxyHeaders = lib.mkOption {
                type = lib.types.attrsOf lib.types.str;
                default = {};
                description = "Headers set from the authenticated SSO gate identity on upstream requests.";
              };

              mTLS.enable = lib.mkOption {
                type = lib.types.bool;
                default = serviceConfig.access.mTLS.cloudflareAccess || !serviceConfig.cloudflare;
                description = "Require a verified client certificate at Nginx or at a declared Cloudflare Access policy.";
              };

              mTLS.cloudflareAccess = lib.mkOption {
                type = lib.types.bool;
                default = false;
                description = "Declare an externally managed Cloudflare Access mTLS policy and restrict the Nginx origin to loopback HTTP. This does not configure or verify the edge policy.";
              };

              mTLS.excludedLocations = lib.mkOption {
                type = lib.types.listOf lib.types.str;
                default = [];
                description = "Nginx URL prefixes that do not require a client certificate.";
              };
            };
          };
          default = {};
        };

        oidc = lib.mkOption {
          type = lib.types.nullOr (lib.types.attrsOf lib.types.anything);
          default = null;
          description = "Kanidm OAuth2 client configuration for this app.";
        };

        oidcSecretSource = lib.mkOption {
          type = lib.types.nullOr lib.types.path;
          default = null;
          description = "SOPS YAML file with this app's client secret under <service-name>-oauth-client-secret.";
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
      (lib.filterAttrs (_name: service: service.enable) config.my.services);
    services.oauth2-proxy.nginx.virtualHosts = lib.mkIf ssoGateProviderConfigured (
      lib.mapAttrs' (
        _name: service:
          lib.nameValuePair (serviceHostname service) {
            allowed_groups = serviceSsoGateAllowedGroups service;
          }
      )
      (lib.filterAttrs (_name: service: service.enable && service.access.ssoGate.enable) config.my.services)
    );
    assertions =
      lib.mapAttrsToList (
        name: service: {
          assertion =
            (service.access.ssoGate.excludedLocations
              == []
              || serviceSsoGateEnabled service)
            && (service.access.ssoGate.proxyHeaders == {} || serviceSsoGateEnabled service)
            && (!serviceSsoGateEnabled service
              || serviceSsoGateAllowedGroups service == null
              || serviceSsoGateAllowedGroups service != []);
          message = "Nginx SSO-gate exceptions for ${name} require a configured SSO gate, and an enabled group filter must allow at least one group.";
        }
      )
      (lib.filterAttrs (_name: service: service.enable) config.my.services)
      ++ lib.mapAttrsToList (name: service: {
        assertion = !service.enable || !service.cloudflare || config.services.cloudflared.enable;
        message = "Cloudflare ingress for ${name} requires an enabled Cloudflare Tunnel.";
      })
      config.my.services;
    environment.persistence = lib.mkMerge (
      map servicePersistence (lib.attrValues (lib.filterAttrs (_name: service: service.enable) config.my.services))
    );

    users.groups.oidc-clients = lib.mkIf (serviceOidcClientUsers != [] || oidcSecrets != {}) {};
    users.users = lib.genAttrs serviceOidcClientUsers (_user: {extraGroups = ["oidc-clients"];});

    my.nginxProxy.oidcClients =
      lib.mapAttrs (_name: service: {
        secretSource = lib.mkDefault service.oidcSecretSource;
      })
      serviceOidcSecretSources;

    sops.secrets = lib.mapAttrs' (_clientId: client:
      lib.nameValuePair client.secretName {
        sopsFile = client.secretSource;
        key = client.secretName;
        format = "yaml";
        owner = lib.mkDefault "root";
        group = lib.mkDefault "oidc-clients";
        mode = lib.mkDefault "0440";
      })
    oidcSecrets;

    services.kanidm.provision.systems.oauth2 = lib.mkIf config.services.kanidm.provision.enable (
      lib.mapAttrs (clientId: registration:
        lib.mkMerge [
          registration
          # Only confidential clients need a secret file; keep an explicit
          # registration path authoritative when one is provided.
          (lib.mkIf (oidcSecrets ? ${clientId} && !(registration.public or false)) {
            basicSecretFile = lib.mkDefault config.sops.secrets.${oidcSecrets.${clientId}.secretName}.path;
          })
        ])
      oidcRegistrations
    );

    services.kanidm.provision.groups = lib.mkIf config.services.kanidm.provision.enable (
      lib.genAttrs kanidmProvisionGroups (_group: {overwriteMembers = false;})
    );
  };
}
