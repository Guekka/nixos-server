{
  config,
  pkgs,
  ...
}: {
  services.mattermost = {
    enable = true;
    siteUrl = "https://mattermost.${config.site.domain}";
    preferNixConfig = true;
    plugins = [
      (pkgs.fetchurl {
        url = "https://github.com/mattermost/mattermost-plugin-calls/releases/download/v0.16.1/com.mattermost.calls-0.16.1.tar.gz";
        hash = "sha256-BCNFmKIxNJnuz0r4SnJn/9apvEjggmTXhJ0EEtFT590=";
      })
    ];
  };

  my.services.mattermost = {
    port = 8065;
    proxyWebsockets = true;
    persistence."/persist/backup".directories = [
      {
        directory = "/var/lib/mattermost";
        mode = "0750";
        user = "mattermost";
        group = "mattermost";
      }
    ];
  };
}
