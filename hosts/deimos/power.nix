{...}: {
  imports = [../common/optional/shutdown-schedule.nix];

  services.logind.settings.Login = {
    HandleLidSwitch = "suspend";
    HandleLidSwitchExternalPower = "ignore";
    HandleLidSwitchDocked = "ignore";
  };

  services.upower = {
    enable = true;
    percentageAction = 10;
    percentageCritical = 10;
    percentageLow = 15;
    criticalPowerAction = "Hibernate";
  };
}
