# Server security model

Start with two questions: Who needs this app, and how do they connect? A browser,
a phone app, and a script may all need different ways in. A public URL doesn't
mean the app has to be open to everyone.

## What we do by default

- Put apps behind Nginx over HTTPS. Don't expose their backend ports.
- Keep admin tools and anything that doesn't need public access on the VPN.
- For browser apps people need to reach from the internet, start with the SSO
  gate.
- Keep the app's own login on. If it supports OIDC, use that for its login.

The SSO gate checks who's signed in before the request reaches the app. It doesn't replace the app's own login or the need to
keep it updated. In particular, don't assume a browser sign-in will work for a
phone app or an API client.

## When the defaults don't fit

- **Admin tools:** Keep them on the VPN if possible. If one must be reachable
  from the internet, restrict the SSO gate to an admin-specific group and keep
  the tool's own admin login.
- **Invited browser users:** Use the SSO gate.
- **Phone apps and API clients:** Keep whichever checks work and use the app's
  own authentication. Make exceptions only for the clients and paths that need
  them. Test the whole workflow, not just sign-in: uploads, playback, and API
  calls can fail separately.
- **Anonymous access:** Make it a deliberate choice, not a workaround for a
  client that can't sign in. Expose only what's needed, prefer read-only access,
  and keep the service separate from other apps.

If the SSO gate doesn't work for an app that isn't meant to be public, require
the VPN or a strong app login. Whenever you turn the gate off, write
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

For direct access, Nginx redirects HTTP to HTTPS. Cloudflare terminates HTTPS
for tunneled apps; tunnel origins do not redirect to HTTPS.
