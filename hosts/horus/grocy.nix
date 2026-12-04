{config, ...}: {
  services.grocy = {
    enable = true;
    hostName = "grocy.${config.site.domain}";

    settings = {
      currency = "EUR";
      culture = "fr";
    };
  };

  my.services.grocy = {
    hostname = config.services.grocy.hostName;
    persistence."/persist/backup".directories = [config.services.grocy.dataDir];
  };
}
