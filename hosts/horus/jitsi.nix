{config, ...}: {
  services.jitsi-meet = {
    enable = true;
    hostName = "jitsi.${config.site.domain}";

    config = {
      prejoinPageEnabled = true;
      disableModeratorIndicator = true;
    };
  };

  my.services.jitsi.hostname = config.services.jitsi-meet.hostName;

  services.jitsi-videobridge.openFirewall = true;
}
