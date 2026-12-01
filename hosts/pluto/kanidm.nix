{
  config,
  pkgs,
  ...
}: let
  authDomain = "auth.${config.site.domain}";
  adminDomain = "kanidm-admin.${config.site.domain}";
  adminSettings = pkgs.writeText "kanidm-admin-production.toml" ''
    [server]
    address = "127.0.0.1:4000"

    [frontend]
    serve_from = "embedded"
    watch = false

    [kanidm]
    url = "https://${authDomain}"

    [testcontainer]
    enabled = false

    [customization]
    page.enabled = false
  '';
in {
  services.kanidm = {
    # kanidm-admin v1.0.1 supports Kanidm 1.11.x ±1 minor version.
    package = pkgs.kanidmWithSecretProvisioning_1_12;

    server = {
      enable = true;
      settings = {
        bindaddress = "127.0.0.1:8443";
        origin = "https://${authDomain}";
        domain = authDomain;
        tls_chain = "/var/lib/acme/${authDomain}/fullchain.pem";
        tls_key = "/var/lib/acme/${authDomain}/key.pem";
        log_level = "info";

        http_client_address_info."x-forward-for" = ["127.0.0.1"];

        online_backup = {
          path = "/var/lib/kanidm/backups";
          schedule = "00 22 * * *";
          versions = 7;
        };
      };
    };

    provision = {
      enable = true;
      idmAdminPasswordFile = config.sops.secrets.kanidm-idm-admin-password.path;

      # Use web_app_users for broad access; immich_users grants Immich-only access.
      groups.immich_users.overwriteMembers = false;

      # Add a user here for access to browser apps and Immich's native OIDC client.
      groups.web_app_users.overwriteMembers = false;
      groups.paperless_admins.overwriteMembers = false;
      groups.grist_users.overwriteMembers = false;
      groups.karakeep_users.overwriteMembers = false;

      systems.oauth2.immich = {
        displayName = "Immich";
        originLanding = "https://immich.${config.site.domain}";
        originUrl = [
          "https://immich.${config.site.domain}/auth/login"
          "https://immich.${config.site.domain}/user-settings"
          "app.immich:///oauth-callback"
        ];
        basicSecretFile = config.sops.secrets.immich-oauth-client-secret.path;
        scopeMaps = {
          immich_users = ["email" "openid" "profile"];
          web_app_users = ["email" "openid" "profile"];
        };
      };

      systems.oauth2.karakeep = {
        displayName = "Karakeep";
        originLanding = "https://bookmarks.${config.site.domain}";
        originUrl = ["https://bookmarks.${config.site.domain}/api/auth/callback/custom"];
        # Karakeep supports public OIDC clients with PKCE, so it does not need a client secret.
        public = true;
        scopeMaps = {
          karakeep_users = ["email" "openid" "profile"];
          web_app_users = ["email" "openid" "profile"];
        };
      };

      systems.oauth2.netdata = {
        displayName = "Netdata";
        originLanding = "https://netdata.${config.site.domain}";
        originUrl = ["https://netdata.${config.site.domain}/oauth2/callback"];
        basicSecretFile = config.sops.secrets.kanidm-netdata-oauth-client-secret.path;
        scopeMaps = {
          web_app_users = ["email" "groups_name" "openid" "profile"];
          paperless_admins = ["email" "groups_name" "openid" "profile"];
          grist_users = ["email" "groups_name" "openid" "profile"];
          karakeep_users = ["email" "groups_name" "openid" "profile"];
        };
      };
    };
  };

  # Give Kanidm its own certificate key instead of access to the shared wildcard key.
  security.acme.certs.${authDomain} = {
    domain = authDomain;
    dnsProvider = "cloudflare";
    dnsAuthoritativePropagationCheck = true;
    dnsRecursivePropagationCheck = false;
    credentialFiles.CF_DNS_API_TOKEN_FILE = config.sops.secrets.cloudflare-lego-token.path;
    group = "kanidm";
    reloadServices = ["kanidm.service"];
  };

  my.services.kanidm = {
    hostname = authDomain;
    upstream = "https://127.0.0.1:8443";
    access.ssoGate.enable = false;
    nginx.locations."^~ /".extraConfig = ''
      proxy_ssl_name ${authDomain};
      proxy_ssl_server_name on;
      proxy_ssl_verify on;
      proxy_ssl_verify_depth 4;
      proxy_ssl_trusted_certificate ${config.security.pki.caBundle};
    '';
  };

  my.services.kanidmAdmin = {
    hostname = adminDomain;
    upstream = "http://127.0.0.1:4000";
    access.ssoGate.enable = false;
    nginx.locations."^~ /" = {
      basicAuthFile = config.sops.secrets.kanidm-admin-basic-auth.path;
      extraConfig = ''
        proxy_set_header Authorization "";
      '';
    };
  };

  virtualisation.oci-containers.containers.kanidm-admin = {
    autoStart = true;
    image = "ghcr.io/zyrakq/kanidm-admin:v1.0.1-minimal";
    volumes = [
      "${adminSettings}:/workspace/app/appsettings.production.toml:ro"
    ];
    environment.APP_ENV = "production";
    extraOptions = [
      # Use host networking so Kanidm remains bound to loopback.
      "--network=host"
      "--add-host=${authDomain}:127.0.0.1"
      "--read-only"
      "--cap-drop=ALL"
      "--security-opt=no-new-privileges"
      "--tmpfs=/tmp:rw,noexec,nosuid,size=32m"
      "--user=65532:65532"
    ];
  };

  sops.secrets = {
    kanidm-idm-admin-password = {
      key = "kanidm-idm-admin-password";
      sopsFile = ./secrets.yaml;
      format = "yaml";
      owner = "kanidm";
      group = "kanidm";
      mode = "0400";
    };

    kanidm-admin-basic-auth = {
      key = "kanidm-admin-basic-auth";
      sopsFile = ./secrets.yaml;
      format = "yaml";
      owner = "nginx";
      group = "nginx";
      mode = "0400";
    };

    kanidm-admin-basic-auth-password = {
      key = "kanidm-admin-basic-auth-password";
      sopsFile = ./secrets.yaml;
      format = "yaml";
      owner = "root";
      group = "root";
      mode = "0400";
    };

    immich-oauth-client-secret = {
      key = "immich-oauth-client-secret";
      sopsFile = ./secrets.yaml;
      format = "yaml";
      owner = "root";
      group = "oidc-clients";
      mode = "0440";
    };
  };

  users.groups.oidc-clients = {};
  users.users.kanidm.extraGroups = ["oidc-clients"];
  users.users.immich.extraGroups = ["oidc-clients"];

  my.services.kanidm.persistence."/persist/backup".directories = [
    {
      directory = "/var/lib/kanidm";
      user = "kanidm";
      group = "kanidm";
      mode = "0700";
    }
  ];
}
