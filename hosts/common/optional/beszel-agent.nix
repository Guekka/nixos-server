{
  config,
  lib,
  ...
}: let
  hostSecrets = ../.. + "/${config.networking.hostName}/beszel-secrets.yaml";
  hubPublicKey = lib.removeSuffix "\n" (builtins.readFile ../beszel-hub.pub);
in {
  services.beszel.agent = {
    enable = true;
    openFirewall = false;
    environment = {
      DISABLE_SSH = "true";
      HUB_URL = "https://metrics.${config.site.domain}";
      KEY = hubPublicKey;
    };
    environmentFile = config.sops.templates.beszel-agent-env.path;
  };

  sops.secrets.beszel-agent-token = {
    sopsFile = hostSecrets;
    format = "yaml";
    key = "beszel-agent-token";
  };

  sops.templates.beszel-agent-env = {
    content = ''
      TOKEN=${config.sops.placeholder.beszel-agent-token}
    '';
    owner = "root";
    group = "root";
    mode = "0400";
  };

  systemd.services.beszel-agent = {
    after = ["sops-install-secrets.service"];
    requires = ["sops-install-secrets.service"];
    serviceConfig.DynamicUser = lib.mkForce false;
  };

  environment.persistence."/persist/backup".directories = [
    {
      directory = "/var/lib/beszel-agent";
      user = "beszel-agent";
      group = "beszel-agent";
      mode = "0750";
    }
  ];
}
