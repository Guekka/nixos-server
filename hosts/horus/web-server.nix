_: {
  my.services.files = {
    subdomain = "files";
    # Public downloads stay open; only the private directory uses the SSO gate.
    location = "^~ /private/";
    access.ssoGate.excludedLocations = ["/"];
    access.mTLS.enable = false;
    nginx = {
      root = "/var/www/files";
      locations."/".tryFiles = "$uri $uri/ =404";
    };
    persistence."/persist/backup".directories = ["/var/www/files"];
  };
}
