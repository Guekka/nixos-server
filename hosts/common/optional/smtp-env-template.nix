# Map app-specific environment variable names to the shared SMTP settings.
{
  config,
  lib,
}: names: let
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
  + "\n"
