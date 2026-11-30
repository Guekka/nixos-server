_: {
  # Shared SMTP account settings for hosts that send application mail.
  bizel.smtp = {
    host = "smtp.purelymail.com";
    port = 587;
    username = "immich@bizel.fr";
  };

  sops.secrets.smtp-password = {
    sopsFile = ../smtp-secrets.yaml;
    key = "smtp-password";
  };
}
