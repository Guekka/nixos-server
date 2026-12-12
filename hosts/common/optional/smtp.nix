{
  config,
  lib,
  ...
}: {
  options.services.smtp = {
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

    startTls = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Use STARTTLS on SMTP connections that begin unencrypted.";
    };

    ignoreCert = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether SMTP clients skip TLS certificate validation.";
    };

    usernameFile = lib.mkOption {
      type = lib.types.str;
      default = config.sops.secrets.smtp-username.path;
      description = "Path to the shared, SOPS-managed SMTP username.";
    };

    passwordFile = lib.mkOption {
      type = lib.types.str;
      default = config.sops.secrets.smtp-password.path;
      description = "Path to the shared, SOPS-managed SMTP password.";
    };

    fromAddressFile = lib.mkOption {
      type = lib.types.str;
      default = config.sops.secrets.smtp-from.path;
      description = "Path to the shared, SOPS-managed SMTP From address.";
    };

    replyToAddressFile = lib.mkOption {
      type = lib.types.str;
      default = config.sops.secrets.smtp-reply-to.path;
      description = "Path to the shared, SOPS-managed SMTP Reply-To address.";
    };

    group = lib.mkOption {
      type = lib.types.str;
      default = "smtp-clients";
      description = "Group allowed to read the shared SMTP password.";
    };
  };

  config = {
    users.groups.${config.services.smtp.group} = {};

    sops.secrets.smtp-password = {
      owner = "root";
      group = config.services.smtp.group;
      mode = "0440";
    };

    sops.secrets.smtp-username = {
      owner = "root";
      group = config.services.smtp.group;
      mode = "0440";
    };
  };
}
