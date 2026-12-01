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
each original under `library/<storage label>/<year>/<month>/<filename>`, so the
backed-up originals stay readable without Immich. Dates rather than albums keep paths
stable, since an asset in several albums follows the most recently created one. Immich
adds a sequence number to a filename that is already taken. Storage labels come from the
`preferred_username` claim when Immich creates an account. After changing the template,
run **Storage Template Migration** in **Administration > Job Queues** to move existing
files.

Machine learning runs on the GPU through the `nvidia` RuntimeClass and the
[device plugin](../../kube-system/nvidia-device-plugin), with ONNX Runtime's CUDA
provider. At startup the TensorRT-RTX plugin warns that it cannot fix its library
symlinks: the container runs as a non-root user on a read-only root filesystem, so the
plugin offers no GPU and Immich keeps CUDA. On this Turing GPU, CUDA is the better
choice, because [TensorRT-RTX on Turing](https://docs.nvidia.com/deeplearning/tensorrt-rtx/latest/getting-started/support-matrix.html)
lacks FP32 matrix multiplication. Revisit this after a GPU upgrade.

## Restore

When the server starts, `app/restore-database.sh` restores the newest dump in
`/data/backups` if the database has never been initialised. It also marks empty
thumbnail and video folders so Immich starts with them. A rebuilt cluster therefore
needs no manual step: VolSync restores `immich`, CloudNativePG creates an empty
database, and the server restores it before starting.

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

After a restore, open **Administration > Job Queues** and run **Generate Thumbnails** and
**Transcode Videos** with **Missing**. Immich also generates missing thumbnails nightly.
