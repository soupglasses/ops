<!--
SPDX-FileCopyrightText: 2026 Sofie <sofie+git@finnes.dev>

SPDX-License-Identifier: 0BSD
-->

# components/volsync

Backs up an application's PVC to its own restic repository in S3, and restores it
automatically when the PVC is created. The PVC's `dataSourceRef` points at a one-shot
ReplicationDestination, so a new claim does not bind until its restore is ready.

> [!NOTE]
> Flux never prunes the PVC. After removing an application, delete its PVC by hand.

## Consuming app contract

Set these in the app's `kustomize.yaml` `postBuild.substitute`:

| Var | Default | Notes |
|---|---|---|
| `APP` | required | PVC name `${APP}`; ReplicationDestination `${APP}-dst`. |
| `VOLSYNC_CAPACITY` | `5Gi` | PVC size. |
| `VOLSYNC_CACHE_CAPACITY` | `10Gi` | Restic cache. It must hold the repository's metadata, not a fraction of the volume. |
| `VOLSYNC_CACHE_SNAPSHOTCLASS` | `openebs-zfs` | Cache StorageClass. |
| `VOLSYNC_STORAGECLASS` | `openebs-zfs` | Must support CSI snapshots. |
| `VOLSYNC_SNAPSHOTCLASS` | `openebs-zfs-snapshot` | Matching VolumeSnapshotClass. |
| `VOLSYNC_SCHEDULE` | `15 6 * * *` | Backup schedule. |

## Backups before maintenance

Trigger every scheduled backup and wait for all of them:

```bash
task volsync:replication-sync
task volsync:replication-sync TIMEOUT=1h
task volsync:replication-sync -- --namespace identity
```

It succeeds only when every source reports a newer successful backup, and reports paused,
unscheduled, non-restic or already-triggered sources as errors. However it ends, it removes only its own
trigger; interrupting it does not cancel backups already running. It checks every source
before triggering any, so one bad source stops the batch, and it waits for a running backup
to finish before requesting a new one. A nonzero exit means the batch is not a recovery
checkpoint.

To inspect a repository directly, `task volsync:restic APP=<app> -- snapshots` runs restic
with the shared backup credentials from `flux-system/cluster-secrets`.

## Restore before first start

> [!WARNING]
> VolSync publishes an **empty** volume when the repository has no snapshot. A Bound PVC or
> a successful mover does not prove recovery.

For an existing application, confirm a known-good off-cluster backup before reconciling. For
a new application, initialize and check its data and take the first backup before adopting
this component; never use that path to work around missing history. OpenLDAP and Minecraft
also refuse to start without their data. See
[the recovery sequence](../../../docs/rke2-operations.md#application-recovery).

## Recovery from the backup repository

Each application's restic repository is its off-cluster recovery source. Nothing checks the
repositories or refreshes the restore image on a schedule; normal operation only backs up and
prunes. On a clean cluster, the ReplicationDestination and the PVC are created together and
the latest backup is restored once. For a storage rebuild on a running cluster, recreate the
destination as well as the PVC so that restore runs again.

To restore a PVC on a running cluster, use the restore tasks. Deleting only the PVC can
reuse the destination's old local image instead of the latest backup.

```bash
task volsync:restore APP=minecraft VERIFY_COMMAND="$RECOVERY_CHECK"
task volsync:restore-pick APP=minecraft VERIFY_COMMAND="$RECOVERY_CHECK"
task volsync:restore-at APP=minecraft AT=<checkpoint-time> VERIFY_COMMAND="$RECOVERY_CHECK"
# OpenLDAP uses APP=openldap-directory NS=identity WORKLOAD=deployment/openldap.
```

The task suspends the application's Flux resources and backup source, stops the workload,
takes a **Retain** rollback snapshot and replaces the claim. It releases its holds only after
`VERIFY_COMMAND` passes; holds that existed before it started stay in place. If it fails or
is interrupted after stopping the workload, writers stay stopped and the holds and rollback
snapshot remain. An earlier failure can leave the restore trigger and recovery lock behind,
which the task reports. Inspect the failure before releasing the
`ops.soupglasses.dev/recovery-operation` annotations by hand.

`VERIFY_COMMAND` runs locally with `APP`, `NS` and `WORKLOAD` exported. It must fail unless
known contents are usable through the application, such as a known world, directory entry,
metric series or log record; a ready pod or an existing directory is not enough. Keep
credentials out of the command and its output.

> [!CAUTION]
> To roll back a data migration, restore the pre-upgrade checkpoint together with its
> original image and configuration, with writers stopped and controllers held while you
> prepare it. Rolling back only the image against migrated data is unsafe, and the task
> does not undo schema changes or prove downgrade support. The rollback snapshot is the state just before the restore, not a pre-upgrade
> checkpoint. Keep backups paused until the restored contents match the desired Git state.

Keep both the rollback snapshot and the backup while diagnosing a failure. After validating,
set the rollback snapshot's bound `VolumeSnapshotContent` deletion policy to
`Delete` before deleting the `VolumeSnapshot`, or the ZFS snapshot stays behind.

## Testing restores

CI runs the restore task's controller, concurrency and failure cases, and restores a
synthetic OpenLDAP directory from its production backup hook. Run the OpenLDAP check locally
with:

```bash
OPENLDAP_ACCESS_TEST=1 mise exec -- python3 -m unittest scripts.test_openldap_access.NativeAccess.test_native_backup_restores_identity_password_and_group_membership -v
```

These do not cover S3, cold credentials or real application data, and a successful live
backup is not proof of restore.

For a standalone restic restore, the archive holds the volume's contents without a prefix:
restore `config/`, `db/` and `backup/` into the data directory. Check that the expected
files exist, since a restore whose filters match nothing still succeeds.
