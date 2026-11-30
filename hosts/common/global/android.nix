{pkgs, ...}: {
  users.users.edgar.extraGroups = ["adbusers"];
  environment.systemPackages = with pkgs; [
    android-tools
  ];
}
