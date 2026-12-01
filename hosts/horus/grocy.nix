{
  config,
  lib,
  ...
}: {
  services.grocy = {
    enable = true;
    hostName = "grocy.${config.site.domain}";

    settings = {
      currency = "EUR";
      culture = "fr";
    };
  };

  services.nginxProxy.virtualHosts.${config.services.grocy.hostName} = {
    useACMEHost = config.site.domain;
    enableACME = lib.mkForce false;
  };

  environment.persistence."/persist/backup" = {
    directories = [config.services.grocy.dataDir];
  };
}
