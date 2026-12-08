<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>
SPDX-License-Identifier: MIT
-->

# Immich

[Immich](https://immich.app) serves the photo library at `immich.home.${DOMAIN}` through
the private Gateway. `app/` holds the server, machine learning, Valkey, the
CloudNativePG database, storage and networking.

## Configuration

`app/immich.json` is Immich's
[configuration file](https://docs.immich.app/install/config-file). Settings it leaves out
keep Immich's defaults, and the settings page is read-only. A change rolls the server out
through the generated ConfigMap name.

## Sign-in

Accounts come from Canaille. `app/oauth2client.yaml` registers a public client, so no
secret exists, and Immich creates each account at its first sign-in. Members of
`immich.user` and `admin` may sign in; Immich makes members of the directory's
`admin` group administrators and re-applies that at every sign-in. Password login and
the first-start administrator sign-up are disabled. Manage membership in Canaille.

The mobile app signs in with the same client through `app.immich:///oauth-callback`.

## Storage

| Volume | Mounted at | Backup |
|---|---|---|
| `immich` | `/data`: `library`, `upload`, `profile`, `backups` | VolSync, 500Gi |
| `immich-generated` | `/data/thumbs`, `/data/encoded-video` | None; regenerated from originals |
| `immich-machine-learning` | `/cache` | None; models download again |
| `immich-postgres-1` | CloudNativePG data | None; restored from dumps in `backups` |

Immich writes a database dump to `/data/backups` every night. Before each VolSync
snapshot, the quiesce step runs `app/backup-database.sh`, which writes one more in
the same format, so every snapshot carries a dump at least as new as its originals.
Uploads continue meanwhile; a file uploaded between the dump and the snapshot is
kept on disk without its database entry. Immich's retention removes older dumps of both
kinds.

The [storage template](https://docs.immich.app/administration/storage-template) files
each original under `library/<storage label>/<album>/<year>/<month>/<filename>`, or
under `Default` in place of the album when the asset is in none, so the backed-up
originals stay readable and sorted without Immich. An asset in several albums follows the
most recently created one. Immich adds a sequence number to a filename that is already
taken. Storage labels come from the `preferred_username` claim when Immich creates an
account.

Immich files an asset when it is uploaded, before the mobile app adds it to an album, and
does not move it when albums change. Run **Storage Template Migration** in
**Administration > Job Queues** after adding to, renaming, or removing albums, and after
changing the template.

Machine learning runs on the GPU through the `nvidia` RuntimeClass and the
[device plugin](../../kube-system/nvidia-device-plugin).

## Restore

Before the server starts, the `restore` sidecar runs `app/restore.sh`, which restores
the newest dump in `/data/backups` if the database has never been initialised. A rebuilt
cluster therefore needs no manual step: VolSync restores `immich`, CloudNativePG creates
an empty database, and the sidecar restores it.

To restore after losing only the database, delete the cluster and let Flux recreate it:

```bash
kubectl -n default scale deployment immich-server --replicas 0
kubectl -n default delete cluster immich-postgres
flux -n default reconcile kustomization immich --with-source
```

To restore the originals and their dump from an earlier backup, use the VolSync helper
with a check that finds a known asset, then delete the database as above:

```bash
task volsync:restore-at APP=immich NS=default WORKLOAD=deployment/immich-server \
  AT=<checkpoint-time> VERIFY_COMMAND="$RECOVERY_CHECK"
```

Thumbnails and encoded videos are not backed up, and the database still lists the lost
files, so Immich's **Missing** runs and nightly jobs skip them. When the thumbnail or
video folder starts empty and the database is not new, the sidecar waits for the server
and starts **Generate Thumbnails** or **Transcode Videos** for every asset, as
**All** in **Administration > Job Queues** does.

The sidecar signs in with an Immich API key, which the `api-key` entry of
`app/secret.sops.yaml` holds. Immich keeps API keys in its database, so every dump
brings the key back with it. To replace the key, sign in as a member of `admin`, open
**Account Settings > API Keys**, and create a key with only the `job.create` permission.
Then write the secret again and encrypt it once:

```bash
sops --encrypt --in-place kubernetes/apps/default/immich/app/secret.sops.yaml
```

If Immich refuses the jobs, as with a dump written before the key existed or after its
owner left `admin`, the sidecar logs the refusal; run the jobs with **All** by hand.
