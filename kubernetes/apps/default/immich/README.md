<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>
SPDX-License-Identifier: MIT
-->

# Immich

[Immich](https://immich.app) serves the photo library at `immich.home.finnes.dev` through
the [private Gateway](../../network/private-gateway/README.md). Machine learning runs on
the GPU.

## Configuration

`app/immich.json` is Immich's
[configuration file](https://docs.immich.app/install/config-file), so the settings page is
read-only. Settings it leaves out keep Immich's defaults.

## Sign-in

Accounts come from Canaille, and Immich creates each one at its first sign-in. Members of
`immich.user` and `admin` may sign in, and members of `admin` are Immich administrators.
Password login is disabled. The mobile app signs in through the same client.

## Storage

| Volume | Holds | Backup |
|---|---|---|
| `immich` | Originals, uploads, profiles and database dumps | VolSync |
| `immich-generated` | Thumbnails and encoded videos | None; regenerated |
| `immich-machine-learning` | Models | None; downloaded again |
| `immich-postgres-1` | Database | None; restored from the dumps |

Before each VolSync snapshot, `app/backup-database.sh` writes a fresh database dump next to
the originals, so every snapshot carries a dump at least as new as its files. Uploads
continue meanwhile, so a file uploaded between the dump and the snapshot can come back
without its database entry.

The [storage template](https://docs.immich.app/administration/storage-template) files each
original under `library/<storage label>/<album>/<year>/<month>/`, so the backed-up library
stays readable without Immich. Immich files an asset at upload and does not move it when
albums change.

> [!TIP]
> Run **Storage Template Migration** in **Administration > Job Queues** after changing
> albums or the template.

## Restore

On a rebuilt cluster nothing is manual: VolSync restores `immich`, CloudNativePG creates an
empty database, and the `restore` sidecar loads the newest dump. It only restores into a
database that has never been initialised. When the thumbnail or
video folder starts empty, the sidecar also queues regeneration for every asset.

To restore after losing only the database, delete the cluster and let Flux recreate it:

```bash
kubectl -n default scale deployment immich-server --replicas 0
kubectl -n default delete cluster immich-postgres
flux -n default reconcile kustomization immich --with-source
```

To go back to an earlier backup, restore `immich` with a check that finds a known asset,
then delete the database as above:

```bash
task volsync:restore-at APP=immich NS=default WORKLOAD=deployment/immich-server \
  AT=<checkpoint-time> VERIFY_COMMAND="$RECOVERY_CHECK"
```

The sidecar queues jobs with the `api-key` entry of `app/secret.sops.yaml`. Immich stores
API keys in its database, so a dump restores the key with it. To replace the key, create
one with only the `job.create` permission under **Account Settings > API Keys** as a member
of `admin`, write it to the Secret and encrypt it once:

```bash
sops --encrypt --in-place kubernetes/apps/default/immich/app/secret.sops.yaml
```

The key stops working if its owner leaves `admin`. If Immich refuses the sidecar's jobs,
it logs the refusal; run them with **All** in
**Administration > Job Queues**.
