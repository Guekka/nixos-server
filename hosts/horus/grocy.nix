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
    # Grocy mobile clients use app authentication and API keys, not proxy SSO or mTLS.
    access.ssoGate.enable = false;
    access.mTLS.enable = false;
    persistence."/persist/backup".directories = [config.services.grocy.dataDir];
  };
}
