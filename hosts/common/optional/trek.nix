{config, ...}: let
  dataDir = "/var/lib/trek";
  port = 40173;
  clientId = "trek";
  clientSecret = "trek-oauth-client-secret";
  domain = "trek.${config.site.domain}";
  authDomain = "auth.${config.site.domain}";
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
    environmentFiles = [config.sops.templates.trek-oauth-env.path];
    environment = {
      APP_URL = "https://${domain}";
      NODE_ENV = "production";
      OIDC_CLIENT_ID = clientId;
      OIDC_DISPLAY_NAME = "Kanidm";
      OIDC_ISSUER = "https://${authDomain}/oauth2/openid/${clientId}";
      TZ = "UTC";
    };
  };

  my.services.trek = {
    upstream = "http://localhost:${toString port}";
    tls.forceSSL = false;
    oidc = {
      displayName = "TREK";
      originLanding = "https://${domain}";
      originUrl = ["https://${domain}/api/auth/oidc/callback"];
      basicSecretFile = config.sops.secrets.${clientSecret}.path;
      scopeMaps.web_app_users = ["email" "openid" "profile"];
    };
    persistence."/persist/backup".directories = [
      {
        directory = dataDir;
        user = "root";
        group = "root";
        mode = "0750";
      }
    ];
  };

  sops.secrets.${clientSecret} = {
    key = clientSecret;
    sopsFile = ../../pluto/secrets.yaml;
    format = "yaml";
    owner = "kanidm";
    group = "kanidm";
    mode = "0400";
  };

  sops.templates.trek-oauth-env = {
    content = ''
      OIDC_CLIENT_SECRET=${config.sops.placeholder.${clientSecret}}
    '';
    owner = "root";
    group = "root";
    mode = "0400";
  };
}
