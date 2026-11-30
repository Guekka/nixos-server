{
  config,
  pkgs,
  ...
}: let
  adminSettings = pkgs.writeText "kanidm-admin-production.toml" ''
    [server]
    address = "0.0.0.0:4000"

    [frontend]
    serve_from = "embedded"
    watch = false

    [kanidm]
    url = "https://auth.bizel.fr"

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
        origin = "https://auth.bizel.fr";
        domain = "auth.bizel.fr";
        tls_chain = "/var/lib/acme/auth.bizel.fr/fullchain.pem";
        tls_key = "/var/lib/acme/auth.bizel.fr/key.pem";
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

      # Add Kanidm Admin users to this group to allow OIDC access to Immich.
      groups.immich_users.overwriteMembers = false;

      # Membership grants access to apps protected by the shared Nginx OIDC proxy.
      groups.web_app_users.overwriteMembers = false;

      # Add members here to grant access to the corresponding application.
      groups.grist_users.overwriteMembers = false;
      groups.karakeep_users.overwriteMembers = false;

      systems.oauth2.immich = {
        displayName = "Immich";
        originLanding = "https://immich.bizel.fr";
        originUrl = [
          "https://immich.bizel.fr/auth/login"
          "https://immich.bizel.fr/user-settings"
          "app.immich:///oauth-callback"
        ];
        basicSecretFile = config.sops.secrets.immich-oauth-client-secret.path;
        scopeMaps.immich_users = ["email" "openid" "profile"];
      };

      systems.oauth2.karakeep = {
        displayName = "Karakeep";
        originLanding = "https://bookmarks.bizel.fr";
        originUrl = ["https://bookmarks.bizel.fr/api/auth/callback/custom"];
        # Karakeep supports public OIDC clients with PKCE, so it does not need a client secret.
        public = true;
        scopeMaps.karakeep_users = ["email" "openid" "profile"];
      };

      systems.oauth2.netdata = {
        displayName = "Netdata";
        originLanding = "https://netdata.bizel.fr";
        originUrl = ["https://netdata.bizel.fr/oauth2/callback"];
        basicSecretFile = config.sops.secrets.kanidm-netdata-oauth-client-secret.path;
        scopeMaps = {
          web_app_users = ["email" "groups_name" "openid" "profile"];
          grist_users = ["email" "groups_name" "openid" "profile"];
          karakeep_users = ["email" "groups_name" "openid" "profile"];
        };
      };
    };
  };

  # Give Kanidm its own certificate key instead of access to the shared wildcard key.
  security.acme.certs."auth.bizel.fr" = {
    domain = "auth.bizel.fr";
    dnsProvider = "cloudflare";
    dnsAuthoritativePropagationCheck = true;
    dnsRecursivePropagationCheck = false;
    credentialFiles.CF_DNS_API_TOKEN_FILE = config.sops.secrets.cloudflare-lego-token.path;
    group = "kanidm";
    reloadServices = ["kanidm.service"];
  };

  services.nginx.virtualHosts."auth.bizel.fr" = {
    useACMEHost = "bizel.fr";
    forceSSL = true;
    locations."/" = {
      proxyPass = "https://127.0.0.1:8443";
      extraConfig = ''
        proxy_ssl_name auth.bizel.fr;
        proxy_ssl_server_name on;
        proxy_ssl_verify on;
        proxy_ssl_trusted_certificate /etc/ssl/certs/ca-certificates.crt;

        proxy_set_header Host $host;
        proxy_set_header X-Forwarded-Proto https;
        proxy_set_header X-Forwarded-Host $host;
        proxy_set_header X-Forwarded-Port 443;
        proxy_set_header X-Forwarded-For $remote_addr;
      '';
    };
  };

  services.nginx.virtualHosts."kanidm-admin.bizel.fr" = {
    useACMEHost = "bizel.fr";
    forceSSL = true;
    locations."/" = {
      proxyPass = "http://127.0.0.1:4000";
      basicAuthFile = config.sops.secrets.kanidm-admin-basic-auth.path;
      extraConfig = ''
        proxy_set_header Authorization "";
        proxy_set_header X-Forwarded-Proto https;
        proxy_set_header X-Forwarded-Host $host;
        proxy_set_header X-Forwarded-Port 443;
      '';
    };
  };

  virtualisation.oci-containers.containers.kanidm-admin = {
    autoStart = true;
    image = "ghcr.io/zyrakq/kanidm-admin:v1.0.1-minimal";
    ports = ["127.0.0.1:4000:4000"];
    volumes = [
      "${adminSettings}:/workspace/app/appsettings.production.toml:ro"
    ];
    environment.APP_ENV = "production";
    extraOptions = [
      "--add-host=auth.bizel.fr:host-gateway"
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
      sopsFile = ./kanidm-secrets.yaml;
      format = "yaml";
      owner = "kanidm";
      group = "kanidm";
      mode = "0400";
    };

    kanidm-admin-basic-auth = {
      key = "kanidm-admin-basic-auth";
      sopsFile = ./kanidm-secrets.yaml;
      format = "yaml";
      owner = "nginx";
      group = "nginx";
      mode = "0400";
    };

    kanidm-admin-basic-auth-password = {
      key = "kanidm-admin-basic-auth-password";
      sopsFile = ./kanidm-secrets.yaml;
      format = "yaml";
      owner = "root";
      group = "root";
      mode = "0400";
    };

    immich-oauth-client-secret = {
      key = "immich-oauth-client-secret";
      sopsFile = ./kanidm-secrets.yaml;
      format = "yaml";
      owner = "kanidm";
      group = "kanidm";
      mode = "0400";
    };
  };

  environment.persistence."/persist/backup".directories = [
    {
      directory = "/var/lib/kanidm";
      user = "kanidm";
      group = "kanidm";
      mode = "0700";
    }
  ];
}
