{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  sopsAgeKeyFile = "/run/user/1000/sops-age/keys.txt";
  sopsAgeKeyDirectory = builtins.dirOf sopsAgeKeyFile;
  removeSopsAgeKeyFile = "${pkgs.coreutils}/bin/rm -f -- ${lib.escapeShellArg sopsAgeKeyFile}";
  passwordEnvironmentVariables = [
    "AR_PASSWORD"
    "BITBUCKET_PASSWORD"
  ];
in {
  imports = [inputs.sops-nix.homeManagerModules.sops];

  sops = {
    defaultSopsFile = ./morpheus-secrets.yaml;
    age = {
      keyFile = sopsAgeKeyFile;
      sshKeyPaths = [];
    };
    secrets =
      lib.genAttrs passwordEnvironmentVariables (_: {})
      // {
        "pingid-unlock-code" = {};
      };
  };

  systemd.user.services.sops-nix.Service = {
    # Avoid an admin-key prompt during automatic secret activation.
    UnsetEnvironment = ["SOPS_AGE_KEY_CMD"];
    ExecStartPre = lib.mkBefore [
      (pkgs.writeShellScript "sops-age-key-from-keepassxc" ''
        set -euo pipefail
        umask 077

        keyDirectory=${lib.escapeShellArg sopsAgeKeyDirectory}
        keyFile=${lib.escapeShellArg sopsAgeKeyFile}
        temporaryKeyFile="$keyFile.tmp"

        ${pkgs.coreutils}/bin/install -d -m 700 "$keyDirectory"
        ${pkgs.coreutils}/bin/chmod 700 "$keyDirectory"
        ${pkgs.coreutils}/bin/rm -f -- "$temporaryKeyFile"

        if ! ${pkgs.libsecret}/bin/secret-tool lookup application nixos-server purpose sops-age host morpheus > "$temporaryKeyFile" 2>/dev/null; then
          ${pkgs.coreutils}/bin/rm -f -- "$temporaryKeyFile"
          printf '%s\n' "Unable to retrieve the SOPS age identity from KeePassXC Secret Service" >&2
          exit 1
        fi

        if [ ! -s "$temporaryKeyFile" ] || ! ${pkgs.age}/bin/age-keygen -y "$temporaryKeyFile" >/dev/null 2>&1; then
          ${pkgs.coreutils}/bin/rm -f -- "$temporaryKeyFile"
          printf '%s\n' "The KeePassXC SOPS age identity is missing or invalid" >&2
          exit 1
        fi

        ${pkgs.coreutils}/bin/chmod 600 "$temporaryKeyFile"
        ${pkgs.coreutils}/bin/mv -f -- "$temporaryKeyFile" "$keyFile"
      '')
    ];
    ExecStartPost = lib.mkAfter [removeSopsAgeKeyFile];
    ExecStopPost = lib.mkAfter [removeSopsAgeKeyFile];
  };

  home.sessionVariablesExtra =
    lib.concatMapStringsSep "\n" (environmentVariable: let
      secretFile = config.sops.secrets.${environmentVariable}.path;
    in ''
      if [ ! -r ${lib.escapeShellArg secretFile} ]; then
        echo "Missing SOPS secret ${environmentVariable}" >&2
        return 1
      fi

      export ${environmentVariable}="$(${pkgs.coreutils}/bin/cat ${lib.escapeShellArg secretFile})"
    '')
    passwordEnvironmentVariables;
}
