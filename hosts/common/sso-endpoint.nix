domain: rec {
  # Nginx's resolver queries this directly and does not apply the OS search suffix.
  host = "pluto.tailf12a4.ts.net";
  port = 4180;
  publicDomain = "sso.${domain}";
  redirectUrl = "https://${publicDomain}/oauth2/callback";
  resolver = "100.100.100.100";
}
