{config, ...}: {
  services.jitsi-meet = {
    enable = true;
    hostName = "jitsi.${config.site.domain}";

    config = {
      prejoinPageEnabled = true;
      disableModeratorIndicator = true;
    };
  };

  services.nginxProxy.virtualHosts.${config.services.jitsi-meet.hostName} = {
    enableACME = false;
    useACMEHost = config.site.domain;
  };

  services.jitsi-videobridge.openFirewall = true;
}
