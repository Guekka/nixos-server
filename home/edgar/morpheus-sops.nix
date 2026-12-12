{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  # This account-local identity is cached unencrypted so SOPS can run before KeePassXC starts.
  sopsAgeKeyFile = "${config.xdg.configHome}/nixos-server/sops-age/keys.txt";
  sopsAgeKeyDirectory = builtins.dirOf sopsAgeKeyFile;
  passwordEnvironmentVariables = [
    "AR_PASSWORD"
    "BITBUCKET_PASSWORD"
  ];
  environmentSecretNames = lib.escapeShellArgs passwordEnvironmentVariables;
  missingEnvironmentSecretCheck = lib.concatStringsSep " || " (
    map (environmentVariable: let
      secretFile = config.sops.secrets.${environmentVariable}.path;
    in "[[ ! -r ${lib.escapeShellArg secretFile} ]]")
    passwordEnvironmentVariables
  );
  exportEnvironmentSecrets = lib.concatStringsSep "\n" (
    map (environmentVariable: let
      secretFile = config.sops.secrets.${environmentVariable}.path;
    in ''
      ${environmentVariable}="$(${pkgs.coreutils}/bin/cat ${lib.escapeShellArg secretFile})"
      export ${environmentVariable}
    '')
    passwordEnvironmentVariables
  );
  withSopsEnv = pkgs.writeShellApplication {
    name = "with-sops-env";
    runtimeInputs = [pkgs.coreutils];
    text = ''
      publishSessionEnvironment=false
      if [[ "''${1:-}" == --session ]]; then
        publishSessionEnvironment=true
        shift
      fi
      if [[ "''${1:-}" == -- ]]; then shift; fi

      if [[ $# -eq 0 ]]; then
        printf '%s\n' "Usage: with-sops-env [--session] [--] <command> [args...]" >&2
        exit 2
      fi

      sopsSecretsReady() {
        if ${missingEnvironmentSecretCheck}; then
          ${pkgs.coreutils}/bin/timeout --signal=TERM --kill-after=2s 10s ${pkgs.systemd}/bin/systemctl --user restart sops-nix.service || return 1
          if ${missingEnvironmentSecretCheck}; then
            return 1
          fi
        fi
        return 0
      }

      if ! sopsSecretsReady; then
        printf '%s\n' "SOPS environment is unavailable. Unlock KeePassXC and retry." >&2
        exit 1
      fi

      ${exportEnvironmentSecrets}

      if [[ $publishSessionEnvironment == true ]]; then
        if ! ${pkgs.systemd}/bin/systemctl --user import-environment ${environmentSecretNames}; then
          printf '%s\n' "Unable to publish SOPS variables to the user systemd manager." >&2
        fi

        if [[ -n "''${DBUS_SESSION_BUS_ADDRESS:-}" ]] && ! ${pkgs.dbus}/bin/dbus-update-activation-environment --systemd ${environmentSecretNames}; then
          printf '%s\n' "Unable to publish SOPS variables to D-Bus activation." >&2
        fi
      fi

      exec "$@"
    '';
  };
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
        atuin_key = {
          sopsFile = ../../hosts/common/secrets.yaml;
          path = "${config.home.homeDirectory}/secrets/atuin_key";
        };
        atuin_session = {
          sopsFile = ../../hosts/common/secrets.yaml;
          path = "${config.home.homeDirectory}/secrets/atuin_session";
        };
      };
  };

  systemd.user.services.sops-nix.Service = {
    # Avoid an admin-key prompt during automatic secret activation.
    UnsetEnvironment = ["SOPS_AGE_KEY_CMD"];
    ExecStartPre = lib.mkBefore [
      (pkgs.writeShellScript "cache-sops-age-key" ''
        set -euo pipefail
        umask 077

        keyDirectory=${lib.escapeShellArg sopsAgeKeyDirectory}
        keyFile=${lib.escapeShellArg sopsAgeKeyFile}

        ${pkgs.coreutils}/bin/install -d -m 700 "$keyDirectory"

        if [ -e "$keyFile" ]; then
          if [ -L "$keyFile" ] || [ ! -f "$keyFile" ] || ! ${pkgs.age}/bin/age-keygen -y "$keyFile" >/dev/null 2>&1; then
            printf '%s\n' "The local SOPS age identity is missing or invalid" >&2
            exit 1
          fi
          ${pkgs.coreutils}/bin/chmod 600 "$keyFile"
          exit 0
        fi

        temporaryKeyFile="$(${pkgs.coreutils}/bin/mktemp "$keyFile.XXXXXX")"
        trap '${pkgs.coreutils}/bin/rm -f -- "$temporaryKeyFile"' EXIT

        if ! ${pkgs.libsecret}/bin/secret-tool lookup application nixos-server purpose sops-age host morpheus > "$temporaryKeyFile" 2>/dev/null; then
          printf '%s\n' "Unable to retrieve the SOPS age identity from KeePassXC Secret Service" >&2
          exit 1
        fi

        if [ ! -s "$temporaryKeyFile" ] || ! ${pkgs.age}/bin/age-keygen -y "$temporaryKeyFile" >/dev/null 2>&1; then
          printf '%s\n' "The KeePassXC SOPS age identity is missing or invalid" >&2
          exit 1
        fi

        ${pkgs.coreutils}/bin/chmod 600 "$temporaryKeyFile"
        ${pkgs.coreutils}/bin/mv -f -- "$temporaryKeyFile" "$keyFile"
        trap - EXIT
      '')
    ];
  };

  # Load secrets before Niri starts, but let Niri start if KeePassXC is locked.
  systemd.user.services.niri.Service.ExecStartPre = lib.mkBefore [
    "-${lib.getExe withSopsEnv} --session true"
  ];

  home.packages = [withSopsEnv];
}
