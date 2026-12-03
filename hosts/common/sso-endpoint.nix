domain: rec {
  host = "pluto";
  port = 4180;
  publicDomain = "sso.${domain}";
  redirectUrl = "https://${publicDomain}/oauth2/callback";
  resolver = "100.100.100.100";
}
