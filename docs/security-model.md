# Server security model

Classify every app by its users and clients. An Internet-facing URL does not
mean anonymous access.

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
  The gate and mTLS default to on per app; they need a host auth endpoint and
  client CA bundle respectively.
- The wrapper adds HSTS, `nosniff`, and a strict referrer policy by default.
- mTLS stays inactive until the host configures
  `my.nginxProxy.mTLS.caBundle`.
- Nginx mTLS protects direct TLS connections. Pluto's Cloudflare Tunnel sends
  HTTP to Nginx, so mTLS must run at Cloudflare or the Tunnel must be bypassed.
