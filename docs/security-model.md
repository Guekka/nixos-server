# Server security model

Start with two questions: Who needs this app, and how do they connect? A browser,
a phone app, and a script may all need different ways in. A public URL doesn't
mean the app has to be open to everyone.

## What we do by default

- Put apps behind Nginx over HTTPS. Don't expose their backend ports.
- Keep admin tools and anything that doesn't need public access on the VPN.
- For browser apps people need to reach from the internet, start with the SSO
  gate. Don't require a client certificate as well unless the app needs it.
- Keep the app's own login on. If it supports OIDC, use that for its login.

mTLS checks the device's certificate. The SSO gate checks who's signed in before
the request reaches the app. Neither replaces the app's own login or the need to
keep it updated. In particular, don't assume a browser sign-in will work for a
phone app or an API client.

## When the defaults don't fit

- **Admin tools:** Keep them on the VPN if possible. If one must be reachable
  from the internet, restrict the SSO gate to an admin-specific group and keep
  the tool's own admin login.
- **Invited browser users:** Keep the SSO gate. Require mTLS when everyone who
  needs access can set up a certificate.
- **Phone apps and API clients:** Keep whichever checks work and use the app's
  own authentication. Make exceptions only for the clients and paths that need
  them. Test the whole workflow, not just sign-in: uploads, playback, and API
  calls can fail separately.
- **Anonymous access:** Make it a deliberate choice, not a workaround for a
  client that can't sign in. Expose only what's needed, prefer read-only access,
  and keep the service separate from other apps.

If neither mTLS nor the SSO gate works for an app that isn't meant to be public,
require the VPN or a strong app login. Whenever you leave both checks off, write
down why and what protects the app instead. Turn off unused features, limit its
data and permissions, keep it updated, and check what's exposed.

Users need to reach Kanidm to sign in, so don't gate the identity provider.
The separate admin UI uses the SSO gate and still requires an admin login.
Keep the Kanidm CLI or host access available for recovery if SSO is down.

## Nix configuration

Configure apps through the shared wrapper rather than adding hosts and locations
directly under `services.nginx`. The wrapper handles TLS, the proxy, and the
default response headers: HSTS, `nosniff`, and a strict referrer policy.

`access.ssoGate` is on by default when the host has an authentication endpoint.
It doesn't set up the app's own OIDC login. The shared SSO client and provider
modules use the same endpoint settings. The client calls the remote endpoint
only when there isn't a local OAuth2 Proxy client. Each host binds its own
secret file.

For direct access, Nginx redirects HTTP to HTTPS. It defaults to checking client
certificates when the SSO gate is disabled. These servers use the same
[client CA bundle](../certs/mtls-client-ca.pem), so the same certificate can work
on more than one server. Nix evaluation fails if an app requires mTLS but its
ingress or trust settings can't support it.

Pluto's Cloudflare Tunnel sends plain HTTP to Nginx, so Cloudflare has to check
client certificates for tunneled apps that require mTLS. Set up the Cloudflare
Access policy for the app's hostname and configure any path exceptions there.
Before relying on it, check that a protected route accepts a valid certificate
and rejects requests without one. Then set `access.mTLS.cloudflareAccess = true`
to tell the wrapper to rely on that policy and restrict the Nginx origin to
loopback. That setting doesn't create or verify the Cloudflare policy.
