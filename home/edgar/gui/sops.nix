{pkgs, ...}: {
  home.packages = [pkgs.sops pkgs.libsecret];
  home.sessionVariables.SOPS_AGE_KEY_CMD = "${pkgs.libsecret}/bin/secret-tool lookup application nixos-server purpose sops-admin";
}
