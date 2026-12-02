# Server security model

Record who uses each app and how they connect. A public URL does not mean
public access.

## Defaults

- Expose apps only through Nginx over HTTPS. Keep backend ports private.
- For apps reachable from the public Internet, require both mTLS and a
  reverse-proxy SSO gate by default.
- Keep the app's own authentication enabled. Prefer native OIDC where supported.
- Use VPN access for administration and services that need no public URL.

mTLS identifies a client device; SSO identifies a user. Neither makes an app
safe after access is granted. A proxy SSO gate is separate from the app's native
OIDC login and may not protect every API or native-client flow.

## Per-app exceptions

An exception applies only to the control that a real client cannot use. Test
the actual browser, mobile, API, upload, and playback flows before removing a
control. Keep the remaining controls in place.

| App use | Policy |
| --- | --- |
| Admin-only | VPN first. Add mTLS and SSO if it must be reachable outside the VPN. |
| Invited browser users | HTTPS and SSO gate. Require mTLS when certificate setup is practical for every user. |
| Native or mobile clients | Prefer native OIDC or app authentication. Add mTLS or a proxy gate only after testing the full client workflow. |
| Anonymous public service | Explicit exception: expose the smallest feature and data set; prefer read-only access and isolate it from other apps. |

If a client cannot use mTLS, keep the SSO gate or use native app authentication.
If it cannot use a proxy gate, keep mTLS or use native app authentication. If
both controls are incompatible, require VPN access or a strong app-level login;
client incompatibility alone is not a reason to allow anonymous access.

Apps with neither mTLS nor an SSO gate need a documented exception and a
compensating control. Disable unused features, restrict data and permissions,
keep the app updated, and monitor its exposure. Keep Kanidm sign-in reachable
for users; protect its admin interface separately with VPN or mTLS and admin
authentication.

## Nix configuration

- App modules declare ingress through one shared wrapper; they do not define
  `services.nginx` hosts or locations directly.
- The wrapper owns TLS, mTLS, the reverse-proxy SSO gate, and proxy setup.
  `access.ssoGate` controls only that gate; it does not configure native app OIDC.
  The gate defaults to on per app and needs a host auth endpoint. mTLS defaults
  to on for direct HTTPS with HTTP redirected.
- Hosts select the shared SSO gate client or provider module. Both use the same
  endpoint settings; the client uses the remote gate only when no local OAuth2
  Proxy client is configured. Host profiles supply only their own secret-file bindings.
- The wrapper adds HSTS, `nosniff`, and a strict referrer policy by default.
- Direct Nginx ingress uses the shared [client CA bundle](../certs/mtls-client-ca.pem)
  by default, so one client certificate works across those servers.
- Pluto's Cloudflare Tunnel forwards HTTP to Nginx, so Nginx cannot verify
  client certificates there. Configure and verify a Cloudflare Access mTLS
  policy for the app hostname before setting `access.mTLS.cloudflareAccess = true`.
  The declaration enables mTLS for the app and makes its Nginx origin
  loopback-only; it does not configure or verify Cloudflare. Configure any
  client-certificate path exceptions at the edge as well. Test both a valid
  client certificate and rejection without one before relying on the policy.
- Explicitly requiring mTLS without a supported ingress and trust configuration
  fails evaluation rather than silently skipping the certificate check.
