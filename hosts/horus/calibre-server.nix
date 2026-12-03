{
  config,
  pkgs,
  ...
}: let
  port = toString config.services.calibre-web.listen.port;
in {
  services = {
    calibre-web = {
      enable = true;
      listen.ip = "::1";
      openFirewall = false;
      package = pkgs.unstable.calibre-web.overridePythonAttrs (old: {
        dependencies =
          old.dependencies
          ++ old.optional-dependencies.kobo
          ++ old.optional-dependencies.metadata;
      });
      options = {
        reverseProxyAuth = {
          enable = true;
          header = "X-User";
        };
        enableBookUploading = true;
        enableBookConversion = true;
        enableKepubify = true;

        calibreLibrary = "/shared/edgar/books";
      };
    };
  };

  my.services.calibre = {
    upstream = "http://[::1]:${port}";
    # Kobo sync keeps Calibre-Web's token authentication rather than browser SSO.
    access.ssoGate.excludedLocations = ["^~ /kobo/"];
    nginx.extraConfig = ''
      underscores_in_headers off;
      ignore_invalid_headers on;

      # fix kobo sync
      proxy_busy_buffers_size   1024k;
      proxy_buffers   4 512k;
      proxy_buffer_size   1024k;

      # allow large books
      client_body_in_file_only clean;
      client_body_buffer_size 32K;

      client_max_body_size 300M;

      sendfile on;
      send_timeout 300s;
    '';
    persistence."/persist/backup".directories = [
      {
        directory = "/var/lib/calibre-web";
        mode = "0750";
        user = "calibre-web";
        group = "calibre-web";
      }
    ];
  };
}
