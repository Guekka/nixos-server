# Backups

Borgmatic backs up `/persist/backup` on each host and `/shared` on Horus.
The first Horus backup after adding `/shared` may require substantial remote
storage and bandwidth; check the quota and review the existing exclusions before
deployment. Paths under `/persist/nobackup` are not backed up.

On PostgreSQL hosts, the Borgmatic service starts the PostgreSQL dump service
and waits for it to succeed before running. The independent dump timer is
disabled. The live PostgreSQL and ClickHouse directories and other changing
application files are not guaranteed to be consistent: use the PostgreSQL
dump for recovery, and arrange a ClickHouse-native backup and application
quiescing or snapshots for consistent application restores.

Run the monitor tests from the repository root with
`python -m unittest discover -s tests -p 'test*borgmatic.py'`.

Repository checks run with backups, including a full archive-data check at
most once a month. The latter reads and decrypts all archive data and can take
a long time. Check `systemctl status borgmatic postgresqlBackup` and
`journalctl -u borgmatic -u postgresqlBackup` on database hosts after deployment.

`borgmatic-monitor` checks every six hours for a failed Borgmatic or PostgreSQL
dump service or the absence of a successful run within 72 hours. Its first
check runs 15 minutes after boot; a new installation reports failure until its
first backup completes. It sends a success or failure ping to a separate
Healthchecks.io check for each host. Inspect `systemctl status borgmatic-monitor` and
`journalctl -u borgmatic-monitor` for failures. A long-running backup can exceed
the 72-hour threshold. A ping failure is reported in the service logs and as a
failed service; Healthchecks alerts when the next expected ping is missed.

## Healthchecks setup

Use the four separate Healthchecks.io checks for deimos, hestia, horus and
pluto. Configure each with a simple schedule with a six-hour period
and a grace time appropriate for the host's normal offline time (for example,
two hours for an always-on server; longer for a laptop). The alert delay for a
missing heartbeat is period plus grace time. Enable and test an email or other
notification integration for each check. New checks do not alert until first
activated by a ping.

Each check has a UUID-based ping URL; an account Management API key is not
needed. Before deploying each host, use SOPS with an authorized decryption
identity to add `borgmatic-healthchecks-url` to its existing
`hosts/<hostname>/secrets.yaml`. Set it to the full UUID-based ping URL for
that host. Use the SOPS editor; do not put the URL in a plaintext file or
shell command. Keep the URLs distinct and private. SOPS activation fails if
the key is missing.

For interactive SOPS use on the desktop hosts, unlock KeePassXC and enable its
Secret Service integration, exposing a database group. Only one Secret Service
provider may own the D-Bus service. Store the admin age identity interactively:

```sh
secret-tool store --label='SOPS admin age key' application nixos-server purpose sops-admin
```

Paste the private age identity at the prompt. For Morpheus home configuration
activation, also store its SOPS age identity:

```sh
secret-tool store --label='Morpheus SOPS age key' application nixos-server purpose sops-age host morpheus
```

SOPS retrieves the admin identity via Secret Service when needed, without
writing a key file. Home Manager retrieves the Morpheus identity from
KeePassXC's Secret Service integration to decrypt home secrets. The database
must be unlocked, and KeePassXC may ask for access approval. The desktop
session must be restarted or Home Manager's session variables sourced after
enabling the configuration.
Adding the admin public key to `.sops.yaml` is not sufficient for existing
files: use an existing authorized identity to run `sops updatekeys` on each
file first. Keep an independent backup of the admin identity and test access
before relying on it. Host boot-time SOPS decryption continues using host keys.

After deployment, run `sudo systemctl start borgmatic-monitor.service` on each
host and verify the corresponding Healthchecks event and notification. Test a
failure and a missed ping without disrupting production backups; remember that
the monitor reports failure until a successful backup has been recorded. Delete
or disable the old shared check after the new checks are working; its exposed
UUID cannot be rotated in place. If retaining it for Horus, it can still be
spoofed until replaced. Healthchecks.io's hosted service sends notification
email itself and does not require the hosts' SMTP configuration.

## Recovery prerequisites

- Keep the Borg repository encryption key (export it if using repokey), the
  passphrase, SSH backup credentials, and a SOPS decryption identity in a
  protected location independent of the hosts and backup repository. Otherwise
  restoring the host key needed to decrypt the secrets can be circular.
- Verify the remote repository is encrypted and restrict its SSH account. Keep
  a separately administered immutable or offline copy: the configured
  repository alone does not protect against a compromised backup client.
- Regularly restore an archive to an isolated machine, verify representative
  files and restore the PostgreSQL dump into a disposable database. Test the
  ClickHouse and application restore procedures separately, and record the
  observed recovery time. Do not overwrite production data during a drill.
