{config, ...}: {
  # Shared SMTP account settings for hosts that send application mail.
  services.smtp = {
    host = "smtp.purelymail.com";
    port = 587;
    secure = false;
    startTls = true;
  };

  sops.secrets.smtp-username = {
    sopsFile = ../secrets.yaml;
    key = "smtp-username";
  };

  sops.secrets.smtp-password = {
    sopsFile = ../secrets.yaml;
    key = "smtp-password";
  };

  sops.secrets.smtp-from = {
    sopsFile = ../secrets.yaml;
    key = "smtp-from";
    group = config.services.smtp.group;
    mode = "0440";
  };

  sops.secrets.smtp-reply-to = {
    sopsFile = ../secrets.yaml;
    key = "smtp-reply-to";
    group = config.services.smtp.group;
    mode = "0440";
  };
}
