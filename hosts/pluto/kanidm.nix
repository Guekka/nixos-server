{
  config,
  pkgs,
  ...
}: let
  authDomain = "auth.${config.site.domain}";
  adminDomain = "kanidm-admin.${config.site.domain}";
  adminSettings = (pkgs.formats.toml {}).generate "kanidm-admin-production.toml" {
    server.address = "127.0.0.1:4000";
    frontend = {
      serve_from = "embedded";
      watch = false;
    };
    kanidm.url = "https://${authDomain}";
    testcontainer.enabled = false;
    customization.page.enabled = false;
  };
in {
  imports = [
    ../common/oidc-clients/actualbudget.nix
    ../common/oidc-clients/paperless.nix
  ];

  services.kanidm = {
    # kanidm-admin v1.0.1 supports Kanidm 1.11.x ±1 minor version.
    package = pkgs.kanidmWithSecretProvisioning_1_12;

    server = {
      enable = true;
      settings = {
        bindaddress = "127.0.0.1:8443";
        origin = "https://${authDomain}";
        domain = authDomain;
        tls_chain = "/var/lib/acme/${config.site.domain}/fullchain.pem";
        tls_key = "/var/lib/acme/${config.site.domain}/key.pem";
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
    };
  };

  # Kanidm shares Nginx's wildcard certificate, so reload it after renewal.
  security.acme.certs.${config.site.domain}.reloadServices = ["kanidm.service"];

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
    actualbudget-oauth-client-secret = {
      sopsFile = ../common/oidc-client-secrets.yaml;
      key = "actualbudget-oauth-client-secret";
      format = "yaml";
      owner = "root";
      group = "oidc-clients";
      mode = "0440";
    };

    paperless-oauth-client-secret = {
      sopsFile = ../common/oidc-client-secrets.yaml;
      key = "paperless-oauth-client-secret";
      format = "yaml";
      owner = "root";
      group = "oidc-clients";
      mode = "0440";
    };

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
  };

  users.groups.oidc-clients = {};
  users.users.kanidm.extraGroups = ["acme" "oidc-clients"];

  my.services.kanidm.persistence."/persist/backup".directories = [
    {
      directory = "/var/lib/kanidm";
      user = "kanidm";
      group = "kanidm";
      mode = "0700";
    }
  ];
}
