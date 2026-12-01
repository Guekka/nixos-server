{
  config,
  lib,
  outputs,
  pkgs,
  ...
}: let
  tailscaleStateDirectory = "${config.home.homeDirectory}/.local/state/tailscale";
in {
  home.packages = [pkgs.tailscale];

  # This non-NixOS client runs without a privileged TUN device. Use
  # `tailscale nc` as an SSH ProxyCommand to reach tailnet peers.
  systemd.user.services.tailscaled = {
    Unit.Description = "Tailscale userspace networking daemon";
    Service = {
      ExecStartPre = "${pkgs.coreutils}/bin/install -d -m 700 ${tailscaleStateDirectory}";
      ExecStart = "${pkgs.tailscale}/bin/tailscaled --tun=userspace-networking --state=${tailscaleStateDirectory}/tailscaled.state --socket=%t/tailscaled.sock";
      Restart = "on-failure";
      RestartSec = "5s";
    };
    Install.WantedBy = ["default.target"];
  };

  programs.fish.functions.tailscale = {
    body = ''
      ${pkgs.tailscale}/bin/tailscale --socket="$XDG_RUNTIME_DIR/tailscaled.sock" $argv
    '';
  };

  # Generate SSH entries for each NixOS host in the flake and route them through Tailscale.
  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    settings =
      {
        "*" = {
          ForwardAgent = false;
          AddKeysToAgent = "no";
          Compression = false;
          ServerAliveInterval = 0;
          ServerAliveCountMax = 3;
          HashKnownHosts = false;
          UserKnownHostsFile = "~/.ssh/known_hosts";
          ControlMaster = "no";
          ControlPath = "~/.ssh/master-%r@%n:%p";
          ControlPersist = "no";
        };
      }
      // lib.genAttrs (builtins.attrNames outputs.nixosConfigurations) (_: {
        User = config.home.username;
        ProxyCommand = "${pkgs.tailscale}/bin/tailscale --socket=$XDG_RUNTIME_DIR/tailscaled.sock nc %h %p";
      });
  };
}
