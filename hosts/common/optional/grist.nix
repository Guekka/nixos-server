{
  config,
  lib,
  ...
}: let
  dataDir = "/var/lib/grist";
  port = 8484;
  domain = "grist.${config.site.domain}";
  smtp = config.services.smtp;
  inherit (config.sops.templates.grist-smtp-env) path;
  # Grist expects JSON strings here, so these credentials must remain JSON-safe.
  transportConfig =
    "{\"host\":\"${smtp.host}\",\"port\":${toString smtp.port},\"secure\":${lib.boolToString smtp.secure},\"auth\":{\"user\":\"${config.sops.placeholder.smtp-username}\",\"pass\":\"${config.sops.placeholder.smtp-password}\"}"
    + lib.optionalString (smtp.startTls && !smtp.secure) ",\"requireTLS\":true"
    + lib.optionalString smtp.ignoreCert ",\"tls\":{\"rejectUnauthorized\":false}"
    + "}";
  fromAddress = "${config.sops.placeholder.smtp-from-local}@${config.sops.placeholder.smtp-from-domain}";
  smtpEnv = ''
    GRIST_NODEMAILER_CONFIG=${transportConfig}
    GRIST_NODEMAILER_SENDER={"email":"${fromAddress}"}
  '';
in {
  sops.templates.grist-smtp-env = {
    content = smtpEnv;
    inherit (smtp) group;
    mode = "0440";
    restartUnits = ["podman-grist.service"];
  };

  systemd.services.podman-grist = {
    requires = ["sops-install-secrets.service"];
    after = ["sops-install-secrets.service"];
  };

  virtualisation.oci-containers.containers.grist = {
    # No services.grist NixOS module exists yet
    image = "gristlabs/grist:1.7.19";
    autoStart = true;
    ports = ["127.0.0.1:${toString port}:${toString port}"];
    volumes = [
      "${dataDir}:/persist"
    ];
    environmentFiles = [path];
    environment = {
      TZ = config.time.timeZone;
      APP_ROOT_URL = "https://${domain}";
      # Keep the existing trusted-header authentication path; SMTP is configured
      # independently through Grist's documented Nodemailer environment settings.
      GRIST_FORWARD_AUTH_HEADER = "X-Email";
    };
  };

  my.services.grist = {
    inherit port;
    proxyWebsockets = true;
    access.ssoGate.allowedGroups = ["grist_users"];
    persistence."/persist/backup".directories = [
      {
        directory = dataDir;
        user = "root";
        group = "root";
        mode = "0750";
      }
    ];
  };
}
