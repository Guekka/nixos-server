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
      from = "${config.sops.placeholder.smtp-from-local}@${config.sops.placeholder.smtp-from-domain}";
      replyTo = config.sops.placeholder.smtp-reply-to;
      secure = lib.boolToString smtp.secure;
      startTls = lib.boolToString smtp.startTls;
      ignoreCert = lib.boolToString smtp.ignoreCert;
    };
  in
    lib.concatStringsSep "\n" (lib.mapAttrsToList (name: envVar: "${envVar}=${values.${name}}") names)
    + "\n";

  renderGristEnvTemplate = let
    smtp = config.services.smtp;
    transportConfig =
      "{\"host\":\"${smtp.host}\",\"port\":${toString smtp.port},\"secure\":${lib.boolToString smtp.secure},\"auth\":{\"user\":\"${config.sops.placeholder.smtp-username}\",\"pass\":\"${config.sops.placeholder.smtp-password}\"}"
      + lib.optionalString (smtp.startTls && !smtp.secure) ",\"requireTLS\":true"
      + lib.optionalString smtp.ignoreCert ",\"tls\":{\"rejectUnauthorized\":false}"
      + "}";
    fromAddress = "${config.sops.placeholder.smtp-from-local}@${config.sops.placeholder.smtp-from-domain}";
  in ''
    GRIST_NODEMAILER_CONFIG=${transportConfig}
    GRIST_NODEMAILER_SENDER={"email":"${fromAddress}"}
  '';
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
      default = config.sops.templates.smtp-from-address.path;
      description = "Path to the shared, SOPS-rendered SMTP From address.";
    };

    fromAddressLocalFile = lib.mkOption {
      type = lib.types.str;
      default = config.sops.secrets.smtp-from-local.path;
      description = "Path to the local part of the shared, SOPS-managed SMTP From address.";
    };

    fromAddressDomainFile = lib.mkOption {
      type = lib.types.str;
      default = config.sops.secrets.smtp-from-domain.path;
      description = "Path to the domain part of the shared, SOPS-managed SMTP From address.";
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

    gristEnvTemplate = lib.mkOption {
      type = lib.types.lines;
      default = renderGristEnvTemplate;
      readOnly = true;
      description = "Render Grist's Nodemailer JSON environment from shared SMTP settings and SOPS secrets.";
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

      smtp-from-local = {
        sopsFile = ../secrets.yaml;
        key = "smtp-from-local";
        owner = "root";
        group = config.services.smtp.group;
        mode = "0440";
      };

      smtp-from-domain = {
        sopsFile = ../secrets.yaml;
        key = "smtp-from-domain";
        owner = "root";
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

    sops.templates.smtp-from-address = {
      content = "${config.sops.placeholder.smtp-from-local}@${config.sops.placeholder.smtp-from-domain}";
      group = config.services.smtp.group;
      mode = "0440";
    };
  };
}
