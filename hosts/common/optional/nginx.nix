{
  config,
  lib,
  outputs,
  ...
}: {
  imports = [outputs.nixosModules.nginxProxy];

  services.nginx = {
    enable = true;
    recommendedTlsSettings = true;
    recommendedProxySettings = true;
    # Shared HTTP-level sizing for the proxy wrapper's generated headers.
    appendHttpConfig = lib.mkAfter ''
      proxy_headers_hash_max_size 1024;
    '';
    recommendedGzipSettings = true;
    recommendedOptimisation = true;
    clientMaxBodySize = "300m";
  };

  networking.firewall.allowedTCPPorts = [80 443];

  # catch-all
  services.nginx.virtualHosts."_" = {
    useACMEHost = config.site.domain;
    forceSSL = true;
    default = true;
    locations."~ .*".return = "403";
  };
}
