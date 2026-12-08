<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>
SPDX-License-Identifier: MIT
-->

# Immich

[Immich](https://immich.app) holds the photo library at `immich.home.finnes.dev`, behind the
[private Gateway](../../network/private-gateway/README.md). Machine learning runs on the GPU.

Settings live in `app/immich.json`, Immich's
[configuration file](https://docs.immich.app/install/config-file). Anything it leaves out
keeps Immich's default. The settings page in the UI is read-only.

## Sign-in

Accounts come from Canaille. Immich creates each one the first time someone signs in.
Members of `immich.user` and `admin` can sign in, and `admin` members are Immich
administrators. There is no password login. The mobile app uses the same sign-in.

## Storage

| Volume | Holds | Backed up |
|---|---|---|
| `immich` | Originals, uploads, profiles and database dumps | Yes, VolSync |
| `immich-generated` | Thumbnails and encoded videos | No, regenerated |
| `immich-machine-learning` | Models | No, downloaded again |
| `immich-postgres-1` | The database | No, restored from the dumps |

Right before each VolSync snapshot, `app/backup-database.sh` writes a fresh database dump
next to the originals. Every snapshot therefore carries a dump at least as new as its
files. Uploads keep working during this, though, and a photo uploaded between the dump and
the snapshot can come back without its database entry.

Originals are filed by the
[storage template](https://docs.immich.app/administration/storage-template) as
`library/<storage label>/<album>/<year>/<month>/`. You can read the backed-up library
without Immich. Immich files a photo once, at upload, and doesn't move it when albums
change.

> [!TIP]
> After changing albums or the template, run **Storage Template Migration** under
> **Administration > Job Queues**.

## Restore

On a rebuilt cluster you don't have to do anything. VolSync restores `immich`,
CloudNativePG creates an empty database, and the `restore` sidecar loads the newest dump.
The sidecar only touches a database that has never been initialised. If the thumbnail or
video folder comes back empty, it also queues regeneration for every asset.

If only the database is lost, delete it and let Flux recreate it:

```bash
kubectl -n default scale deployment immich-server --replicas 0
kubectl -n default delete cluster immich-postgres
flux -n default reconcile kustomization immich --with-source
```

To go back to an earlier backup, restore `immich` first, with a check that finds a photo
you know is there. Then delete the database as above.

```bash
task volsync:restore-at APP=immich NS=default WORKLOAD=deployment/immich-server \
  AT=<checkpoint-time> VERIFY_COMMAND="$RECOVERY_CHECK"
```

### The sidecar's API key

The sidecar queues its jobs with the `api-key` entry in `app/secret.sops.yaml`. Immich keeps
API keys in its database, so the key comes back with every dump. It stops working if its
owner leaves `admin`.

To replace it:

1. Sign in as a member of `admin` and open **Account Settings > API Keys**.
2. Create a key with only the `job.create` permission.
3. Write it to the Secret and encrypt the file once:

   ```bash
   sops --encrypt --in-place kubernetes/apps/default/immich/app/secret.sops.yaml
   ```

When Immich refuses the sidecar's jobs, the sidecar logs it. Run the jobs yourself with
**All** under **Administration > Job Queues**.
