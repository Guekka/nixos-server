{
  config,
  pkgs,
  ...
}: let
  dataDir = "/var/lib/actualbudget";
  port = 3750;
  clientId = "actualbudget";
  client = (import ../common/oidc-clients.nix config.site.domain).${clientId};
  inherit (client) registration;
  clientSecretPath = config.sops.secrets.${config.my.nginxProxy.oidcClients.${clientId}.secretName}.path;
  authDomain = "auth.${config.site.domain}";
in {
  services.actual.package = pkgs.unstable.actual-server.overrideAttrs (old: {
    patches =
      (old.patches or [])
      ++ [
        ../../pkgs/patches/actual-server-oidc-es256.patch
      ];
  });

  services.actual = {
    enable = true;
    user = "actualbudget";
    group = "actualbudget";
    settings = {
      hostname = "127.0.0.1";
      inherit port dataDir;
      serverFiles = "${dataDir}/server-files";
      userFiles = "${dataDir}/user-files";
    };
  };

  users.groups.actualbudget = {};
  users.users.actualbudget = {
    isSystemUser = true;
    group = "actualbudget";
  };

  systemd.services.actual = {
    requires = ["actualbudget-data-ownership.service"];
    after = ["actualbudget-data-ownership.service"];
    environment = {
      ACTUAL_OPENID_CLIENT_ID = clientId;
      ACTUAL_OPENID_CLIENT_SECRET_FILE = clientSecretPath;
      ACTUAL_OPENID_DISCOVERY_URL = "https://${authDomain}/oauth2/openid/${clientId}/.well-known/openid-configuration";
      ACTUAL_OPENID_AUTH_METHOD = "openid";
      ACTUAL_OPENID_ENFORCE = "false";
      ACTUAL_OPENID_SERVER_HOSTNAME = registration.originLanding;
      ACTUAL_USER_CREATION_MODE = "login";
    };
  };

  # The OCI container ran as root. Hand its existing files to the native
  # service account before starting Actual, while preserving file modes/data.
  systemd.services.actualbudget-data-ownership = {
    description = "Set Actual Budget data ownership";
    before = ["actual.service"];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      ${pkgs.coreutils}/bin/install -d -m 0700 -o actualbudget -g actualbudget ${dataDir}
      data_dir="$(${pkgs.coreutils}/bin/realpath -e ${dataDir})"
      ${pkgs.coreutils}/bin/chown -R actualbudget:actualbudget "$data_dir"
    '';
  };

  my.services.actualbudget = {
    user = "actualbudget";
    inherit (client) subdomain;
    inherit port;
    oidc = registration;
    oidcSecretSource = client.secretSource;
    # Native clients use Actual's OIDC flow and app API; a proxy gate or client
    # certificate would block those requests.
    access.ssoGate.enable = false;
    persistence."/persist/backup".directories = [
      {
        directory = dataDir;
        user = "actualbudget";
        group = "actualbudget";
        mode = "0700";
      }
    ];
  };
}
