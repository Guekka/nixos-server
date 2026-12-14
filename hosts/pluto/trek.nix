{
  config,
  lib,
  ...
}: let
  dataDir = "/var/lib/trek";
  port = 40173;
  clientId = "trek";
  clientSecret = config.my.nginxProxy.oidcClients.${clientId}.secretName;
  inherit ((import ../common/oidc-clients.nix config.site.domain).${clientId}) registration;
  authDomain = "auth.${config.site.domain}";
  smtp = config.services.smtp;
  smtpEnv = import ../common/optional/smtp-env-template.nix {inherit config lib;};
in {
  systemd.tmpfiles.rules = [
    "d ${dataDir} 0755 root root - -"
    "d ${dataDir}/data 0755 root root - -"
    "d ${dataDir}/uploads 0755 root root - -"
    "d ${dataDir}/uploads/files 0755 root root - -"
    "d ${dataDir}/uploads/covers 0755 root root - -"
    "d ${dataDir}/uploads/avatars 0755 root root - -"
    "d ${dataDir}/uploads/photos 0755 root root - -"
  ];

  virtualisation.oci-containers.containers.trek = {
    image = "mauriceboe/trek:3.1.2";
    autoStart = true;
    ports = ["127.0.0.1:${toString port}:3000"];
    volumes = [
      "${dataDir}/data:/app/data"
      "${dataDir}/uploads:/app/uploads"
    ];
    environmentFiles = [
      config.sops.templates.trek-oauth-env.path
      config.sops.templates.trek-smtp-env.path
    ];
    environment = {
      APP_URL = registration.originLanding;
      NODE_ENV = "production";
      OIDC_CLIENT_ID = clientId;
      OIDC_DISPLAY_NAME = "Kanidm";
      OIDC_ISSUER = "https://${authDomain}/oauth2/openid/${clientId}";
      SMTP_HOST = smtp.host;
      SMTP_PORT = toString smtp.port;
      SMTP_SKIP_TLS_VERIFY = lib.boolToString smtp.ignoreCert;
      TZ = "UTC";
    };
  };

  my.services.trek = {
    upstream = "http://localhost:${toString port}";
    oidcSecretSource = ./secrets.yaml;
    oidc = registration;
    persistence."/persist/backup".directories = [
      {
        directory = dataDir;
        user = "root";
        group = "root";
        mode = "0750";
      }
    ];
  };

  sops.templates.trek-oauth-env = {
    content = ''
      OIDC_CLIENT_SECRET=${config.sops.placeholder.${clientSecret}}
    '';
    owner = "root";
    group = "root";
    mode = "0400";
  };

  sops.templates.trek-smtp-env = {
    content = smtpEnv {
      username = "SMTP_USER";
      password = "SMTP_PASS";
      from = "SMTP_FROM";
    };
    owner = "root";
    group = "root";
    mode = "0400";
  };
}
