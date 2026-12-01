_: let
  dataDir = "/var/lib/trilium";
  port = 42710;
in {
  services.trilium-server = {
    enable = true;
    inherit dataDir port;
  };

  my.services.trilium = {
    inherit port;
    proxyWebsockets = true;
    persistence."/persist/backup".directories = [
      {
        directory = dataDir;
        user = "trilium";
        group = "trilium";
      }
    ];
  };
}
