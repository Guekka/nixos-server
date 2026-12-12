{pkgs, ...}: {
  programs.zoxide = {
    enable = true;
    # v0.11 reads the existing db.txt; release 26.11's v0.10 ignores it.
    package = pkgs.unstable.zoxide;
    enableBashIntegration = true;
    enableFishIntegration = true;
  };

  myHome.impermanence.passthrough."/persist/backup".directories = [
    ".local/share/zoxide"
  ];
}
