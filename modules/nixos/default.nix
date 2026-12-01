{
  nginxProxy = {
    imports = [
      ./nginx-proxy.nix
      ./nginx-proxy-mtls.nix
    ];
  };
  wallabag = import ./wallabag.nix;
}
