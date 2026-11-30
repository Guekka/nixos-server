{
  config,
  lib,
  ...
}: {
  options.bizel.smtp = {
    host = lib.mkOption {
      type = lib.types.str;
      description = "Hostname of the SMTP submission server.";
    };

    port = lib.mkOption {
      type = lib.types.port;
      description = "SMTP submission port.";
    };

    secure = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Use implicit TLS, typically on port 465; false uses STARTTLS when available, typically on port 587.";
    };

    ignoreCert = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether SMTP clients skip TLS certificate validation.";
    };

    username = lib.mkOption {
      type = lib.types.str;
      description = "SMTP username or account identifier.";
    };

    passwordFile = lib.mkOption {
      type = lib.types.str;
      default = config.sops.secrets.smtp-password.path;
      description = "Path to the shared, SOPS-managed SMTP password.";
    };

    group = lib.mkOption {
      type = lib.types.str;
      default = "smtp-clients";
      description = "Group allowed to read the shared SMTP password.";
    };
  };

  config = {
    users.groups.${config.bizel.smtp.group} = {};

    sops.secrets.smtp-password = {
      owner = "root";
      group = config.bizel.smtp.group;
      mode = "0440";
    };
  };
}
