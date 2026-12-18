# Mnema for Unraid

Community Apps templates for [Mnema Talk](https://mnema.xyz), a small
self-hosted home for one community (text channels, drop-in voice Talks and
screen sharing), for its media store, and for **Mnemo**, its self-hosted AI
helper bot.

| App | Template | Needs | Guide |
|---|---|---|---|
| Mnema Talk | `templates/mnema-talk.xml` | PostgreSQL 18 and SeaweedFS-Mnema, installed first | [install guide](https://github.com/mnema-xyz/talk/blob/main/doc/platform-notes.md#install-on-unraid-via-community-apps) |
| SeaweedFS-Mnema | `templates/seaweedfs-mnema.xml` | nothing | same guide |
| Mnemo | `templates/mnemo.xml` | a Talk server 3.1+, an AI provider key | [install guide](https://github.com/mnema-xyz/talk-mnemo-bot/blob/main/README.md#install-on-unraid) |

## Mnema Talk in three containers

Mnema Talk keeps its data in PostgreSQL and its media in S3 storage. On Unraid
each one is a container of its own, installed from the *Apps* tab in this
order:

1. **postgresql18** from *jj9987's Repository* (the official `postgres:18` image, an existing Community
   Apps template). Set *POSTGRES_USER* to `mnema`, *POSTGRES_DB* to
   `mnema_talk` and a password from `openssl rand -hex 32`. If a container
   named `postgresql18` already runs for another app, give this one its own
   name (for example `postgresql18-mnema`) and its own data path.
2. **SeaweedFS-Mnema** (this repository): the official `chrislusf/seaweedfs`
   image as a private S3 store. Pick an access key and a secret key. Only the
   S3 port is published, and it refuses every request without the key.
3. **Mnema-Talk** (this repository): enter the database URL
   `postgres://mnema:PASSWORD@UNRAID-IP:5432/mnema_talk?sslmode=disable`, the
   media storage address `http://UNRAID-IP:8333` with the same two keys, a JWT
   secret and the admin password.

All three run on the default bridge network and reach each other through the
Unraid server's address. Never forward ports 5432, 8333 or 8080 on your router;
only HTTPS (through your reverse proxy) and the voice ports.

Turn on *Autostart* for all three in the Docker tab, in the order postgresql18,
SeaweedFS-Mnema, Mnema-Talk, with a wait of 10 seconds after the first two:
Talk exits when the database is not up yet when it starts.

## Image tags and pinning (decision)

The templates use minor-version tags (`mnemo:0.1`, `mnema-talk:3.3`, a
SeaweedFS minor) and not digests. This is a deliberate, accepted trade-off:
Unraid's update check compares the tag, so a digest pin would never offer
patch updates and installs would silently stay on vulnerable builds. The cost
is that a registry tag can move; the images are published only from the
owners' release pipelines. Move to a new minor release by reading the
changelog and editing the tag by hand.

`pending/mnema-talk.xml.pending` is parked and not scanned. Its
`ComposeSourceCommit` tracks `main`; **before the compose package is
published, pin it to the exact post-merge commit SHA** with `pin-commit.sh`
(`scripts/check-pin.sh` checks the pin is reachable from `origin/main`).

## Upgrading Mnemo from a root-run install

Mnemo now runs as `--user 99:100 --read-only`. An install from before this
change may have root-owned files in its appdata folder (the daily token-count
state in `/data`), which the container can then no longer write. Run once,
then restart Mnemo:

```sh
chown -R 99:100 /mnt/user/appdata/mnemo
```

(Use your own *Appdata path*.) The image needs no root and has no init step
that could do this itself. New installs are unaffected.

## Rotating keys (leaked JWT secret)

Both the Docker template and the compose stack pass `JWT_SECRET_PREVIOUS`,
`DATA_KEY` and `DATA_KEY_PREVIOUS` through (advanced fields in the template,
`.env` entries in the compose stack). If the JWT secret leaks: copy the old
value into `JWT_SECRET_PREVIOUS`, set a new `JWT_SECRET`, restart the
container, then run `rotate-keys` as described under "Rotating keys" in the
Talk docs (https://github.com/mnema-xyz/talk/blob/main/doc/operations.md).
Set `DATA_KEY` (`openssl rand -hex 32`) to keep two-factor, webhook and push
secrets under a key of their own; without it they are sealed under the JWT
secret. Clear the `*_PREVIOUS` values after rotation.

## Backups

`scripts/mnema-talk-backup.sh` makes a consistent backup of the three
containers: it stops Talk and SeaweedFS for a few seconds, dumps the database
with `pg_dump`, archives the SeaweedFS folder, copies the three Docker
templates (they hold your secrets) and starts both again. Then it imports the
dump into a throwaway PostgreSQL container as a restore test and writes the
result to the Talk container's *Backup status folder*, so Admin > Status shows
it. Copying the PostgreSQL appdata folder while the database runs is no
backup.

Install the *User Scripts* plugin, save the script to
`/boot/config/plugins/user.scripts/mnema-talk-backup.sh`, add a user script
with this content and schedule it daily:

```sh
#!/bin/bash
BACKUP_DIR=/mnt/user/backups/mnema-talk KEEP_DAYS=14 \
  bash /boot/config/plugins/user.scripts/mnema-talk-backup.sh
```

Set `PG_CONTAINER`, `S3_CONTAINER` or `TALK_CONTAINER` as well when your
containers have other names than `postgresql18`, `SeaweedFS-Mnema` and
`Mnema-Talk`.

**Restore** a backup folder (`B` below) into the same three containers:

1. Stop Mnema-Talk and SeaweedFS-Mnema.
2. Replace the database:
   `docker exec postgresql18 sh -c 'dropdb -U mnema --force mnema_talk && createdb -U mnema mnema_talk'`, then
   `gunzip -c B/postgres.sql.gz | docker exec -i postgresql18 psql -U mnema -d mnema_talk -v ON_ERROR_STOP=1 -q`.
3. Replace the media: empty the SeaweedFS-Mnema appdata folder and run
   `tar xzf B/seaweedfs.tar.gz -C /mnt/user/appdata/seaweedfs-mnema`.
4. Start SeaweedFS-Mnema, then Mnema-Talk. The templates in `B/templates` hold
   the settings, including the secrets, of the backed-up install.

## Files

| Path | What |
|---|---|
| `templates/mnema-talk.xml` | Mnema Talk (single container) |
| `templates/seaweedfs-mnema.xml` | SeaweedFS as the Talk media store (single container) |
| `templates/mnemo.xml` | Mnemo (single container) |
| `mnema-talk/compose.yaml`, `mnema-talk/.env.example` | the whole stack for the Compose Manager plugin, an alternative to the three templates |
| `pending/mnema-talk.xml.pending` | a compose package draft, parked until the Community Apps compose package contract is published (not scanned) |
| `ca_profile.xml` | repository profile |
| `icon.png`, `icon-mnemo.png`, `icon-seaweedfs.png` | app icons (256x256); the SeaweedFS icon is the upstream logo (Apache-2.0) |
| `pin-commit.sh` | pins the compose draft to the commit of `mnema-talk/` |
| `scripts/check-docs.sh` | checks the upgrade note and pinning notes are present |
| `scripts/mnema-talk-backup.sh` | nightly backup with restore test for the three-container install |

Support: [Talk issues](https://github.com/mnema-xyz/talk/issues) (Talk and
SeaweedFS-Mnema), [Mnemo issues](https://github.com/mnema-xyz/talk-mnemo-bot/issues).
License: AGPL-3.0 (Mnema Talk and these templates); Mnemo is MIT; SeaweedFS is
Apache-2.0.
