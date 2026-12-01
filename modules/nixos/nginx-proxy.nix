{
  config,
  lib,
  options,
  ...
}: {
  options.services.nginxProxy.virtualHosts = lib.mkOption {
    type = options.services.nginx.virtualHosts.type;
    default = {};
    description = "Application Nginx virtual hosts.";
  };

  config.services.nginx.virtualHosts = config.services.nginxProxy.virtualHosts;
}
