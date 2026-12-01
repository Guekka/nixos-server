{pkgs, ...}: {
  services = {
    calibre-web = {
      enable = true;
      package = pkgs.unstable.calibre-web.overridePythonAttrs (old: {
        dependencies =
          old.dependencies
          ++ old.optional-dependencies.kobo
          ++ old.optional-dependencies.metadata;
      });
      options = {
        enableBookUploading = true;
        enableBookConversion = true;
        enableKepubify = true;

        calibreLibrary = "/shared/edgar/books";
      };
    };
  };

  my.services.calibre = {
    upstream = "http://[::1]:8083";
    # Kobo sync and ebook clients use direct endpoints; proxy SSO and mTLS block them.
    access.ssoGate.enable = false;
    access.mTLS.enable = false;
    nginx.locations."^~ /".extraConfig = ''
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
