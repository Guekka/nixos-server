{config, ...}: {
  # Shared SMTP account settings for hosts that send application mail.
  services.smtp = {
    host = "smtp.purelymail.com";
    port = 587;
    username = "immich@${config.site.domain}";
  };

  sops.secrets.smtp-password = {
    sopsFile = ../secrets.yaml;
    key = "smtp-password";
  };
}
