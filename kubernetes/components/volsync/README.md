<!--
SPDX-FileCopyrightText: 2026 Sofie <sofie+git@finnes.dev>

SPDX-License-Identifier: 0BSD
-->

# components/volsync

Backs up an application's PVC to its own restic repository in S3 and restores it
automatically when the PVC is created. The PVC's `dataSourceRef` points at the
ReplicationDestination, so the volume populator blocks binding until the restore is
ready.

Set `APP` in the app's `postBuild.substitute`; the PVC is `${APP}` and the destination
`${APP}-dst`. The other `VOLSYNC_*` variables in the manifests have defaults. The
storage class must support CSI snapshots. The restic cache must hold the repository's
metadata, not a fraction of the volume.

## Restoring

VolSync publishes an **empty** image when no snapshot matches, so a Bound PVC proves
nothing. Applications whose data must exist check for it before starting. Confirm a
known-good off-cluster backup before reconciling an existing application. A new
application initializes and validates its data, takes a first backup, then adopts this
component; never use that path to skip missing history. Recovery order and older
recovery points are in [RKE2 operations](../../../docs/rke2-operations.md#application-recovery).

Deleting only the PVC can reuse the destination's old local image. To restore one PVC
on a running cluster, use the restore tasks, which request a fresh restore first:

```bash
task volsync:restore APP=minecraft VERIFY_COMMAND="$RECOVERY_CHECK"
task volsync:restore-pick APP=minecraft VERIFY_COMMAND="$RECOVERY_CHECK"
task volsync:restore-at APP=minecraft AT=<checkpoint-time> VERIFY_COMMAND="$RECOVERY_CHECK"
# OpenLDAP uses APP=openldap-directory NS=identity WORKLOAD=deployment/openldap.
```

The helper holds the Flux and backup controllers, stops the workload, takes a
**Retain** rollback snapshot and replaces the claim. `VERIFY_COMMAND` runs with `APP`,
`NS` and `WORKLOAD` exported and must fail unless known contents are usable through the
application; readiness is not enough. On failure the writers stay stopped and the
snapshot is kept; inspect it before releasing the
`ops.soupglasses.dev/recovery-operation` annotations. After validation, set the
snapshot content's deletion policy to `Delete` before deleting the `VolumeSnapshot`,
or the ZFS snapshot stays behind.

A restore rolls back data, not the image or schema. To undo a migration, pair the
pre-upgrade checkpoint with its original image and configuration.

## Backups before maintenance

```bash
task volsync:replication-sync
```

This triggers every scheduled restic source and waits until each reports a newer
successful run, then removes its own manual triggers. It confirms that backups ran, not
that they restore.

## Restic by hand

`backup .` stores the volume contents without a prefix, so restore `config/`, `db/` and
`backup/` straight into the data directory. Check that the required files exist: a
restore whose include filters match nothing still succeeds.
