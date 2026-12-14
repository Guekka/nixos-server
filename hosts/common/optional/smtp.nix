{
  config,
  lib,
  ...
}: let
  renderEnvTemplate = names: let
    smtp = config.services.smtp;
    values = {
      inherit (smtp) host;
      port = toString smtp.port;
      username = config.sops.placeholder.smtp-username;
      password = config.sops.placeholder.smtp-password;
      from = config.sops.placeholder.smtp-from;
      replyTo = config.sops.placeholder.smtp-reply-to;
      secure = lib.boolToString smtp.secure;
      startTls = lib.boolToString smtp.startTls;
      ignoreCert = lib.boolToString smtp.ignoreCert;
    };
  in
    lib.concatStringsSep "\n" (lib.mapAttrsToList (name: envVar: "${envVar}=${values.${name}}") names)
    + "\n";
in {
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

    envTemplate = lib.mkOption {
      type = lib.types.functionTo lib.types.lines;
      default = renderEnvTemplate;
      readOnly = true;
      description = "Render app-specific environment variable names from shared SMTP settings and SOPS secrets.";
    };

    group = lib.mkOption {
      type = lib.types.str;
      default = "smtp-clients";
      description = "Group allowed to read the shared SMTP password.";
    };
  };

  config = {
    services.smtp = {
      host = "smtp.purelymail.com";
      port = 587;
      secure = false;
      startTls = true;
    };

    users.groups.${config.services.smtp.group} = {};

    sops.secrets = {
      smtp-username = {
        sopsFile = ../secrets.yaml;
        key = "smtp-username";
        owner = "root";
        group = config.services.smtp.group;
        mode = "0440";
      };

      smtp-password = {
        sopsFile = ../secrets.yaml;
        key = "smtp-password";
        owner = "root";
        group = config.services.smtp.group;
        mode = "0440";
      };

      smtp-from = {
        sopsFile = ../secrets.yaml;
        key = "smtp-from";
        group = config.services.smtp.group;
        mode = "0440";
      };

      smtp-reply-to = {
        sopsFile = ../secrets.yaml;
        key = "smtp-reply-to";
        group = config.services.smtp.group;
        mode = "0440";
      };
    };
  };
}
