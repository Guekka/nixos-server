{
  config,
  lib,
  ...
}: let
  dataDir = "/var/lib/tandoor-recipes";
  smtp = config.services.smtp;
  smtpEnv = import ../common/optional/smtp-env-template.nix {inherit config lib;};
in {
  services.tandoor-recipes = {
    enable = true;
    port = 7453;
    extraConfig = {
      # See https://docs.tandoor.dev/install/manual/#nginx
      GUNICORN_MEDIA = true;
      MEDIA_ROOT = "${dataDir}/media";
      ALLOWED_HOSTS = "tandoor.${config.site.domain}";
      EMAIL_HOST = smtp.host;
      EMAIL_PORT = toString smtp.port;
      EMAIL_USE_TLS = lib.boolToString smtp.startTls;
      EMAIL_USE_SSL = lib.boolToString smtp.secure;
    };
  };

  my.services.tandoor = {
    port = config.services.tandoor-recipes.port;
    persistence."/persist/backup".directories = [
      {
        directory = dataDir;
        user = "tandoor_recipes";
        group = "tandoor_recipes";
      }
    ];
  };

  systemd.services.tandoor-recipes.serviceConfig.EnvironmentFile = [
    config.sops.templates.tandoor-smtp-env.path
  ];

  sops.templates.tandoor-smtp-env = {
    content = smtpEnv {
      username = "EMAIL_HOST_USER";
      password = "EMAIL_HOST_PASSWORD";
      from = "DEFAULT_FROM_EMAIL";
    };
    owner = "root";
    group = "root";
    mode = "0400";
  };
}
