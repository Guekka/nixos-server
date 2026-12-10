_: {
  networking = {
    hostName = "deimos";
    interfaces.eno1.useDHCP = true;
  };

  services.tailscale.extraUpFlags = ["--exit-node" "horus" "--exit-node-allow-lan-access"];

  time.timeZone = "Europe/Amsterdam";
}
