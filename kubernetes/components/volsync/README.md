<!--
SPDX-FileCopyrightText: 2026 Sofie <sofie+git@finnes.dev>

SPDX-License-Identifier: 0BSD
-->

# components/volsync

This component backs up an application's PVC to its own restic repository in S3, and
restores it when the PVC is created. The PVC's `dataSourceRef` points at a one-shot
ReplicationDestination, so a new claim won't bind until its restore is ready.

- [Using the component](#using-the-component)
- [Backing up before maintenance](#backing-up-before-maintenance)
- [Restoring before first start](#restoring-before-first-start)
- [Recovery from the backup repository](#recovery-from-the-backup-repository)
- [Testing restores](#testing-restores)

> [!NOTE]
> Flux never prunes the PVC. When you remove an application, delete its PVC by hand.

## Using the component

Set these in the app's `kustomize.yaml` under `postBuild.substitute`:

| Var | Default | Notes |
|---|---|---|
| `APP` | required | PVC name `${APP}`; ReplicationDestination `${APP}-dst`. |
| `VOLSYNC_CAPACITY` | `5Gi` | PVC size. |
| `VOLSYNC_CACHE_CAPACITY` | `10Gi` | Restic cache. Size it to fit the repository's metadata. |
| `VOLSYNC_CACHE_SNAPSHOTCLASS` | `openebs-zfs` | Cache StorageClass. |
| `VOLSYNC_STORAGECLASS` | `openebs-zfs` | Must support CSI snapshots. |
| `VOLSYNC_SNAPSHOTCLASS` | `openebs-zfs-snapshot` | Matching VolumeSnapshotClass. |
| `VOLSYNC_SCHEDULE` | `15 6 * * *` | Backup schedule. |

## Backing up before maintenance

Trigger every scheduled backup and wait for all of them to finish:

```bash
task volsync:replication-sync
```

Give it longer, or limit it to one namespace:

```bash
task volsync:replication-sync TIMEOUT=1h
task volsync:replication-sync -- --namespace identity
```

It checks every source before triggering any. A paused, unscheduled, non-restic or
already-triggered source is an error and stops the whole batch. If a backup is already
running, it waits for that one before asking for a new one. It only succeeds once every
source reports a newer successful backup.

Whether it succeeds or fails, it removes only its own trigger, and interrupting it leaves
running backups to finish. A nonzero exit means you don't have a recovery checkpoint.

To look inside a repository, run restic with the shared backup credentials from
`flux-system/cluster-secrets`:

```bash
task volsync:restic APP=<app> -- snapshots
```

## Restoring before first start

> [!WARNING]
> When the repository has no snapshot, VolSync hands out an **empty** volume, and the PVC
> still binds and the mover still reports success.

For an existing application, confirm there is a good off-cluster backup before you
reconcile. For a new one, set up and check its data, then take the first backup, and only
then adopt this component. Never use that route to paper over missing history.

OpenLDAP and Minecraft also refuse to start without their data. The full order is in
[the recovery sequence](../../../docs/rke2-operations.md#application-recovery).

## Recovery from the backup repository

Each application's restic repository is its off-cluster recovery source. Nothing checks
those repositories or refreshes the restore image on a schedule. Day to day, VolSync only
backs up and prunes.

On a clean cluster, the ReplicationDestination and the PVC are created together, and the
latest backup is restored once. Rebuilding storage on a running cluster is different:
recreate the destination along with the PVC, or the restore won't run again.

To restore a single PVC on a running cluster, use the restore tasks. Deleting the PVC on its
own can reuse the destination's old local image instead of the latest backup.

```bash
task volsync:restore APP=minecraft VERIFY_COMMAND="$RECOVERY_CHECK"
task volsync:restore-pick APP=minecraft VERIFY_COMMAND="$RECOVERY_CHECK"
task volsync:restore-at APP=minecraft AT=<checkpoint-time> VERIFY_COMMAND="$RECOVERY_CHECK"
# OpenLDAP needs WORKLOAD=deployment/openldap FLUX_KS=openldap in the environment,
# with APP=openldap-directory NS=identity.
```

The task:

1. Suspends the application's Flux resources and its backup source.
2. Stops the workload.
3. Takes a **Retain** rollback snapshot.
4. Replaces the claim.
5. Runs `VERIFY_COMMAND`, and releases its holds only if that passes.

Holds that were there before it started stay in place. If it fails after stopping the
workload, writers stay stopped and the holds and rollback snapshot remain. A failure before
that point can leave the restore trigger and the recovery lock behind; the task tells you
when it does. Work out what went wrong before you release the
`ops.soupglasses.dev/recovery-operation` annotations by hand.

`VERIFY_COMMAND` runs on your machine with `APP`, `NS` and `WORKLOAD` exported. It has to
fail unless known contents work through the application: a known world, a directory entry,
a metric series, a log record. A ready pod or an existing directory isn't enough. Keep
credentials out of the command and its output.

> [!CAUTION]
> To roll back a data migration, restore the pre-upgrade checkpoint together with its
> original image and configuration. Stop the writers and hold the controllers while you
> prepare it. Rolling back only the image against migrated data is unsafe, and the task
> won't undo schema changes or prove a downgrade works. The rollback snapshot is the state
> just before the restore, not a pre-upgrade checkpoint. Keep backups paused until the
> restored contents match what Git declares.

While you diagnose a failure, keep both the rollback snapshot and the backup. Once the
restore checks out, set the rollback snapshot's bound `VolumeSnapshotContent` deletion
policy to `Delete` before you delete the `VolumeSnapshot`. Otherwise the ZFS snapshot stays
behind.

## Testing restores

CI runs the restore task's controller, concurrency and failure cases. It also restores a
synthetic OpenLDAP directory from its production backup hook. You can run that one locally:

```bash
OPENLDAP_ACCESS_TEST=1 mise exec -- python3 -m unittest scripts.test_openldap_access.NativeAccess.test_native_backup_restores_identity_password_and_group_membership -v
```

None of this covers S3, cold credentials or real application data, so it can't tell you
whether a live backup restores.

For a standalone restic restore, the archive holds the volume's contents with no prefix.
Restore `config/`, `db/` and `backup/` into the data directory, then check the files are
there. A restore whose filters match nothing still reports success.
