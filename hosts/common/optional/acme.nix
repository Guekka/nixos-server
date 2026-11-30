{config, ...}: {
  # Enable acme for usage with nginx vhosts
  security.acme = {
    defaults.email = "trucmuche909@gmail.com";
    acceptTerms = true;

    certs."${config.site.domain}" = {
      domain = "*.${config.site.domain}";
      dnsProvider = "cloudflare";
      dnsAuthoritativePropagationCheck = true;
      dnsRecursivePropagationCheck = false;
      credentialFiles = {CF_DNS_API_TOKEN_FILE = config.sops.secrets.cloudflare-lego-token.path;};
    };
  };

  environment.persistence = {
    "/persist/backup".directories = ["/var/lib/acme"];
  };

  sops.secrets.cloudflare-lego-token = {
    sopsFile = ../secrets.yaml;
  };

  users.users.nginx.extraGroups = ["acme"];
}
