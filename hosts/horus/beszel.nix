{
  config,
  lib,
  pkgs,
  ...
}: let
  email = config.security.acme.defaults.email;
  dataDir = config.services.beszel.hub.dataDir;
  mkSystem = name: host: token: {
    inherit name host token;
    port = 45876;
    users = [email];
  };
in {
  imports = [../common/optional/beszel-agent.nix];

  services.beszel.hub = {
    enable = true;
    dataDir = "/var/lib/beszel-hub";
    environment = {
      APP_URL = "https://metrics.${config.site.domain}";
      DISABLE_SSH = "true";
      TRUSTED_AUTH_HEADER = "X-Email";
      TRUSTED_PROXY_IPS = "127.0.0.1/32";
      USER_EMAIL = email;
    };
    environmentFile = config.sops.templates.beszel-hub-env.path;
  };

  users = {
    users.beszel-hub = {
      isSystemUser = true;
      group = "beszel-hub";
    };
    groups.beszel-hub = {};
  };

  sops.secrets = {
    beszel-admin-password = {
      sopsFile = ./beszel-secrets.yaml;
      format = "yaml";
      key = "beszel-admin-password";
    };
    beszel-hub-private-key = {
      sopsFile = ./beszel-secrets.yaml;
      format = "yaml";
      key = "beszel-hub-private-key";
      owner = "beszel-hub";
      group = "beszel-hub";
      mode = "0400";
    };
    beszel-agent-token-pluto = {
      sopsFile = ../pluto/beszel-secrets.yaml;
      format = "yaml";
      key = "beszel-agent-token";
    };
    beszel-agent-token-hestia = {
      sopsFile = ../hestia/beszel-secrets.yaml;
      format = "yaml";
      key = "beszel-agent-token";
    };
    beszel-agent-token-deimos = {
      sopsFile = ../deimos/beszel-secrets.yaml;
      format = "yaml";
      key = "beszel-agent-token";
    };
  };

  sops.templates = {
    beszel-hub-env = {
      content = ''
        USER_PASSWORD=${config.sops.placeholder.beszel-admin-password}
      '';
      owner = "root";
      group = "root";
      mode = "0400";
    };
    # Beszel treats config.yml as authoritative and removes systems not listed.
    # Keep every managed host in this list.
    beszel-hub-config = {
      content = lib.generators.toYAML {} {
        systems = [
          (mkSystem "Horus" "horus" config.sops.placeholder.beszel-agent-token)
          (mkSystem "Pluto" "pluto" config.sops.placeholder.beszel-agent-token-pluto)
          (mkSystem "Hestia" "hestia" config.sops.placeholder.beszel-agent-token-hestia)
          (mkSystem "Deimos" "deimos" config.sops.placeholder.beszel-agent-token-deimos)
        ];
      };
      owner = "beszel-hub";
      group = "beszel-hub";
      mode = "0400";
    };
  };

  systemd.services.beszel-hub = {
    after = ["sops-install-secrets.service"];
    requires = ["sops-install-secrets.service"];
    serviceConfig = {
      DynamicUser = lib.mkForce false;
      ExecStartPre = lib.mkBefore [
        "${lib.getExe' pkgs.coreutils "install"} -m 0400 ${config.sops.templates.beszel-hub-config.path} ${dataDir}/config.yml"
        "${lib.getExe' pkgs.coreutils "install"} -m 0400 ${config.sops.secrets.beszel-hub-private-key.path} ${dataDir}/id_ed25519"
      ];
    };
  };

  my.services.beszel = {
    subdomain = "metrics";
    port = config.services.beszel.hub.port;
    user = "beszel-hub";
    proxyWebsockets = true;
    access.ssoGate.excludedLocations = ["/api/beszel/agent-connect"];
    nginx.locations."/api/beszel/agent-connect".extraConfig = ''
      proxy_read_timeout 3600s;
      proxy_send_timeout 3600s;
    '';
    persistence."/persist/backup".directories = [
      {
        directory = "/var/lib/beszel-hub";
        user = "beszel-hub";
        group = "beszel-hub";
        mode = "0750";
      }
    ];
  };
}
