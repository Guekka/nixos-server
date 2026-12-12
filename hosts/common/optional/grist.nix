{
  config,
  lib,
  pkgs,
  ...
}: let
  dataDir = "/var/lib/grist";
  port = 8484;
  domain = "grist.${config.site.domain}";
  smtp = config.services.smtp;
  smtpEnvFile = "/run/grist-smtp/env";
in {
  systemd.services.grist-smtp-env = {
    description = "Generate Grist SMTP environment from shared SOPS secrets";
    after = ["sops-install-secrets.service"];
    requires = ["sops-install-secrets.service"];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      RuntimeDirectory = "grist-smtp";
      RuntimeDirectoryMode = "0700";
    };
    script = ''
      ${pkgs.python3}/bin/python3 - \
        ${lib.escapeShellArg smtp.usernameFile} \
        ${lib.escapeShellArg smtp.passwordFile} \
        ${lib.escapeShellArg smtp.fromAddressFile} \
        ${lib.escapeShellArg smtp.host} \
        ${toString smtp.port} \
        ${lib.boolToString smtp.secure} \
        ${lib.boolToString smtp.startTls} \
        ${lib.boolToString smtp.ignoreCert} \
        ${lib.escapeShellArg smtpEnvFile} <<'PY'
      import json
      import os
      import sys

      username_path, password_path, from_path, host, port, secure, start_tls, ignore_cert, output = sys.argv[1:]

      def read_secret(path):
          with open(path, encoding="utf-8") as secret_file:
              return secret_file.read().rstrip("\r\n")

      username = read_secret(username_path)
      password = read_secret(password_path)
      sender = read_secret(from_path)
      if not username or not password or not sender:
          raise SystemExit("Grist SMTP requires non-empty shared SMTP secrets")

      transport = {
          "host": host,
          "port": int(port),
          "secure": secure.lower() == "true",
          "auth": {"user": username, "pass": password},
      }
      if start_tls.lower() == "true" and secure.lower() != "true":
          transport["requireTLS"] = True
      if ignore_cert.lower() == "true":
          transport["tls"] = {"rejectUnauthorized": False}

      with open(output, "w", encoding="utf-8") as env_file:
          env_file.write(
              "GRIST_NODEMAILER_CONFIG="
              + json.dumps(transport, separators=(",", ":"))
              + "\n"
          )
          env_file.write(
              "GRIST_NODEMAILER_SENDER="
              + json.dumps({"email": sender}, separators=(",", ":"))
              + "\n"
          )
      os.chmod(output, 0o600)
      PY
    '';
  };

  systemd.services.podman-grist = {
    after = ["grist-smtp-env.service"];
    requires = ["grist-smtp-env.service"];
    partOf = ["grist-smtp-env.service"];
  };

  sops.secrets.smtp-username.restartUnits = ["grist-smtp-env.service" "podman-grist.service"];
  sops.secrets.smtp-password.restartUnits = ["grist-smtp-env.service" "podman-grist.service"];
  sops.secrets.smtp-from.restartUnits = ["grist-smtp-env.service" "podman-grist.service"];

  virtualisation.oci-containers.containers.grist = {
    # No services.grist NixOS module exists yet
    image = "gristlabs/grist:1.7.19";
    autoStart = true;
    ports = ["127.0.0.1:${toString port}:${toString port}"];
    volumes = [
      "${dataDir}:/persist"
    ];
    environmentFiles = [smtpEnvFile];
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
