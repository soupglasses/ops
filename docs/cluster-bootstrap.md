<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: 0BSD
-->

# Rebuild the cluster from S3 backups

This guide replaces the Kubernetes cluster on a host that is already set up. RKE2 starts
from empty state, Flux recreates the applications from Git, and VolSync restores their
volumes from S3. There is no etcd restore. Applications without backups, such as
VictoriaMetrics, VictoriaLogs and Jellyfin, start empty.

For a fresh OS, first do the host setup in the [Ansible guide](../ansible/README.md).

1. [Prepare your workstation](#1-prepare-your-workstation)
2. [Back up and uninstall the old cluster](#2-back-up-and-uninstall-the-old-cluster)
3. [Bootstrap](#3-bootstrap)
4. [Watch and validate the recovery](#4-watch-and-validate-the-recovery)

> [!NOTE]
> `task rke2:bootstrap` does nothing while RKE2 is running or starting. To rebuild a
> running cluster, uninstall it first.

## 1. Prepare your workstation

Run everything from this repository on a trusted workstation:

```bash
mise install
task ansible:deps
```

Before you remove anything, make sure you have, independently of the cluster:

- The SOPS age identity that decrypts the inventory and the Kubernetes Secrets.
- Your login with sudo on the host, reachable as `nas` through your SSH configuration.
- Console access, in case the network goes away.
- Access to the S3 backup repositories. Their restic passwords and credentials are in
  the encrypted cluster configuration.
- The pinned images and charts, or a tested mirror of them. VolSync restores volume
  contents only.

Keep secret values out of command arguments and shell history.

Review the inventory in `ansible/inventories/home/`. The ZFS pool and the Kubernetes
dataset parent it names must already exist. Bootstrap never formats disks or creates a
pool.

## 2. Back up and uninstall the old cluster

1. Check that each application's backup restores, and that you hold the recovery keys.
   A successful upload doesn't prove a backup restores.
2. Take a fresh backup of everything you can watch:

   ```bash
   task volsync:replication-sync
   ```

3. Uninstall RKE2:

   ```bash
   task rke2:uninstall NODE=nas
   ```

   The task takes fresh backups once more, holds the backup schedules and the Flux
   writers so nothing races the teardown, and then runs RKE2's own
   [uninstaller](https://docs.rke2.io/install/uninstall). If preparing fails, it stops
   before uninstalling and tries to restore the schedules and Flux. The S3 repositories
   and the local volumes stay.

## 3. Bootstrap

```bash
task rke2:bootstrap
```

On a stopped host, bootstrap refuses to run over leftover RKE2 server state. If the
uninstall failed, fix that first. Don't delete state to get past the check.

Before RKE2 starts, bootstrap lists the old OpenEBS volumes it will erase: the PVC
datasets under the Kubernetes dataset parent, older PVC datasets directly under the pool,
and hostpath volumes under `/var/openebs/local`, with their snapshots and clones.

> [!CAUTION]
> Confirming permanently deletes every listed volume, including any rollback copies. Read
> the list before you type the confirmation the prompt asks for (`DELETE` and the dataset
> parent).

Unexpected names, mounted volumes, outside clone dependencies or volumes that changed
since the listing stop the cleanup. The pool, the empty parent and unrelated datasets
stay. When there is nothing to delete, there is no prompt.

RKE2 then installs at the pinned release, and Flux imports its Git and SOPS credentials
and rebuilds the applications. Each new PVC waits for its VolSync restore, and
applications refuse to start without their data. Old data volumes are never reused as
recovery input.

To connect to a different prepared host, pass Ansible options after `--`. Paths are
relative to `ansible/`:

```bash
task rke2:bootstrap -- -i inventories/home/hosts.yml -e ansible_host=<address>
```

If RKE2 is running but the Flux handoff failed, bootstrap won't run again. Fix the
reported problem and resume only the handoff:

```bash
task ansible:bootstrap-flux
```

## 4. Watch and validate the recovery

Fetch a new administrator kubeconfig, then watch in separate terminals:

```bash
task kube:kubeconfig
flux get kustomizations -A --watch
flux get helmreleases -A --watch
kubectl get pods -A --watch
kubectl get pvc -A
kubectl get replicationdestinations,replicationsources -A
```

PVCs stay Pending while VolSync downloads their data. For a restore that seems stuck,
look at the snapshots and events:

```bash
kubectl get volumesnapshots -A
kubectl get events -A --sort-by=.lastTimestamp
```

> [!WARNING]
> Don't remove a `dataSourceRef`, initialize an empty backup repository or bypass a
> startup check to get an application Ready. To restore an older recovery point, follow
> [application recovery](rke2-operations.md#application-recovery) before the application
> starts.

Once everything is up:

1. Check the restored contents of every application with backups, such as LDAP users and
   group membership over TLS, and the Minecraft world. Check that VictoriaMetrics and
   VictoriaLogs accept and return new data.
2. Check new writes and the public endpoints.
3. Verify the host and take fresh backups:

   ```bash
   task ansible:verify
   task volsync:replication-sync
   ```

Writes made after the last completed backup before the uninstall are lost.

## If you cancel the uninstall

If the old cluster survives a cancelled uninstall, check its application storage, then
release the backup and Flux hold:

```bash
task volsync:resume NODE=nas
```

Don't run this against a new cluster. Bootstrap removes the hold and rebuilds the normal
schedules from Git.
