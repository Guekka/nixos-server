{
  config,
  lib,
  ...
}: let
  smtpEnv = import ../common/optional/smtp-env-template.nix {inherit config lib;};
  serviceHostname = service:
    if service.hostname != null
    then service.hostname
    else "${service.subdomain}.${config.site.domain}";

  endpoints =
    lib.mapAttrsToList (_name: service: let
      hostname = serviceHostname service;
    in {
      name = hostname;
      group = "Websites";
      url = "https://${hostname}";
      interval = "1m";
      # SSO redirects or missing root pages still prove the service responds.
      conditions = ["[STATUS] < 500"];
      alerts = [{type = "email";}];
    })
    config.my.services;
in {
  services.gatus = {
    enable = true;
    environmentFile = config.sops.templates.gatus-alerts.path;
    settings = {
      inherit endpoints;
      storage = {
        type = "sqlite";
        path = "/var/lib/gatus/gatus.db";
      };
      alerting.email = {
        from = "\${GATUS_SMTP_FROM}";
        username = "\${GATUS_SMTP_USERNAME}";
        password = "\${GATUS_SMTP_PASSWORD}";
        host = config.services.smtp.host;
        port = config.services.smtp.port;
        to = config.security.acme.defaults.email;
        default-alert = {
          enabled = true;
          failure-threshold = 3;
          success-threshold = 2;
          send-on-resolved = true;
        };
      };
    };
  };

  sops.templates.gatus-alerts = {
    content = smtpEnv {
      from = "GATUS_SMTP_FROM";
      username = "GATUS_SMTP_USERNAME";
      password = "GATUS_SMTP_PASSWORD";
    };
    owner = "root";
    group = "root";
    mode = "0400";
  };

  systemd.services.gatus = {
    after = [
      "sops-install-secrets.service"
      "systemd-tmpfiles-setup.service"
    ];
    requires = ["sops-install-secrets.service"];
  };

  # systemd requires this shared parent to be private for DynamicUser state dirs.
  systemd.tmpfiles.rules = ["z /var/lib/private 0700 root root -"];

  my.services.gatus = {
    subdomain = "status";
    port = config.services.gatus.settings.web.port;
    persistence."/persist/backup".directories = [
      {
        directory = "/var/lib/private/gatus";
        user = "gatus";
        group = "gatus";
        mode = "0750";
      }
    ];
  };

  users = {
    users.gatus = {
      isSystemUser = true;
      group = "gatus";
    };
    groups.gatus = {};
  };
}
