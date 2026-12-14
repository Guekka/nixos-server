{
  config,
  lib,
  ...
}: let
  smtp = config.services.smtp;
  smtpEnv = import ../common/optional/smtp-env-template.nix {inherit config lib;};
in {
  services.plausible = {
    enable = true;

    mail.smtp = {
      hostAddr = smtp.host;
      hostPort = smtp.port;
      enableSSL = smtp.secure;
      inherit (smtp) passwordFile;
    };

    server = {
      baseUrl = "https://plausible.${config.site.domain}";
      port = 4004;
      secretKeybaseFile = config.sops.secrets.plausibleKey.path;
    };
  };

  systemd.services.plausible.serviceConfig.EnvironmentFile = [
    config.sops.templates.plausible-smtp-env.path
  ];

  sops.templates.plausible-smtp-env = {
    content = smtpEnv {
      from = "MAILER_EMAIL";
      username = "SMTP_USER_NAME";
    };
    owner = "root";
    group = "root";
    mode = "0400";
  };

  my.services.plausible = {
    port = config.services.plausible.server.port;
    # Keep public tracking assets and event ingestion reachable without login.
    access.ssoGate.excludedLocations = ["/js/" "/api/event"];
  };

  environment.etc = {
    # From https://github.com/plausible/hosting/tree/master/clickhouse
    "clickhouse-server/config.d/nologs.xml".text = ''
      <clickhouse>
          <logger>
              <level>warning</level>
              <console>true</console>
          </logger>
          <query_thread_log remove="remove"/>
          <query_log remove="remove"/>
          <text_log remove="remove"/>
          <trace_log remove="remove"/>
          <metric_log remove="remove"/>
          <asynchronous_metric_log remove="remove"/>
          <session_log remove="remove"/>
          <part_log remove="remove"/>
      </clickhouse>
    '';

    "clickhouse-server/users.d/nologs.xml".text = ''
      <clickhouse>
          <profiles>
              <default>
                  <log_queries>0</log_queries>
                  <log_query_threads>0</log_query_threads>
              </default>
          </profiles>
      </clickhouse>
    '';
  };

  my.services.plausible.persistence."/persist/backup".directories = [
    {
      directory = "/var/lib/clickhouse";
      mode = "0750";
      user = "clickhouse";
      group = "clickhouse";
    }
    {
      directory = "/var/lib/private/plausible";
      mode = "0750";
      user = "plausible";
      group = "plausible";
    }
  ];

  sops.secrets = {
    plausibleAdmin = {
      sopsFile = ./secrets.yaml;
    };
    plausibleKey = {
      sopsFile = ./secrets.yaml;
    };
    plausibleCookiePath = {
      sopsFile = ./secrets.yaml;
    };
  };
}
