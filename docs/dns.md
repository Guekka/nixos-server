# Cloudflare service DNS

The `dns-sync` flake app derives DNSControl records from Horus's `my.services` declarations. Each declared service hostname is a DNS-only CNAME to `horus.<site-domain>` with a five-minute TTL, so a new Horus service gets a record on the next sync without adding it in the Cloudflare dashboard.

Run a read-only preview first:

```sh
nix run .#dns-sync -- preview
```

Apply the reviewed changes:

```sh
nix run .#dns-sync -- push
```

The app reads the existing `cloudflare-lego-token` SOPS secret at runtime; it does not place the decrypted token in the Nix store or repository. The token needs Cloudflare Zone Read and DNS Edit permissions for the zone. DNSControl is invoked as a one-shot command, not a resident service.

The zone uses DNSControl's `NO_PURGE` mode to preserve existing records that aren't represented by Horus services. This means removing a service from Nix will not automatically delete its old DNS record; remove such stale records deliberately after reviewing them.
