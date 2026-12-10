{
  lib,
  pkgs,
  ...
}: {
  services.cliphist.enable = true;

  systemd.user.services.cliphist-secret-cleanup = {
    Unit.Description = "Remove secret-like text from clipboard history";
    Service = {
      Type = "oneshot";
      ExecStart = "${lib.getExe pkgs.python3} ${./cliphist-secret-cleanup.py} --cliphist ${lib.getExe pkgs.cliphist}";
    };
  };

  systemd.user.timers.cliphist-secret-cleanup = {
    Unit.Description = "Daily cleanup of secret-like clipboard history entries";
    Timer = {
      OnCalendar = "daily";
      Persistent = true;
    };
    Install.WantedBy = ["timers.target"];
  };

  myHome.impermanence.passthrough."/persist/nobackup".directories = [
    # Keep clipboard history across impermanent boots without including it in backups.
    ".cache/cliphist"
  ];
}
