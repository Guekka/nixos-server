_: let
  dataDir = "/var/lib/actualbudget";
  port = 3750;
  version = "26.8.1";
in {
  users.users.actualbudget = {
    group = "actualbudget";
    isSystemUser = true;
  };
  users.groups.actualbudget = {};

  virtualisation.oci-containers.containers.actualbudget = {
    autoStart = true;
    image = "ghcr.io/actualbudget/actual-server:${version}";
    ports = ["127.0.0.1:${toString port}:5006"];
    volumes = ["${dataDir}/:/data"];
  };

  my.services.actualbudget = {
    subdomain = "actual";
    inherit port;
    # Native mobile clients use Actual's API; proxy SSO and mTLS would block them.
    access.ssoGate.enable = false;
    access.mTLS.enable = false;
    persistence."/persist/backup".directories = [
      {
        directory = dataDir;
        user = "actualbudget";
        group = "actualbudget";
      }
    ];
  };
}
