<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: 0BSD
-->

# Rebuild the Kubernetes cluster from S3 backups

This replaces the cluster on a prepared host: RKE2 starts with fresh state, Flux
recreates applications from Git, and VolSync restores backed-up volumes from S3. There
is no etcd restore. For a new OS, run the host setup in [the Ansible guide](../ansible/README.md)
first; bootstrap needs the configured ZFS pool and never creates one.

## 1. Prepare

From the repository root:

```bash
mise install
mise exec -- task ansible:deps
```

Have these available independently of the cluster: the SOPS age identity, a sudo
login reachable as `nas` through your SSH configuration, console access, and the S3
repositories. VolSync restores volume contents, not images, so the pinned images and
charts must still be fetchable.

## 2. Back up and uninstall

```bash
task volsync:replication-sync
task rke2:uninstall NODE=nas
```

Uninstall runs fresh backups, holds further backups and Flux writers, then runs RKE2's
own `rke2-uninstall.sh`. It keeps the S3 repositories and leaves local volumes for the
bootstrap prompt.

## 3. Bootstrap

```bash
task rke2:bootstrap
```

On a running cluster this does nothing. On a stopped host it refuses leftover RKE2
server state, lists the old OpenEBS volumes, and asks you to type
`DELETE zfspool/k8s` before removing them. It then installs the pinned RKE2, imports
the Flux credentials, and hands over to Flux. Fresh PVCs restore through their VolSync
`dataSourceRef`, and applications refuse to start on missing data.

If RKE2 is running but the Flux handoff failed, fix the cause and run
`task ansible:bootstrap-flux`.

## 4. Validate

```bash
task kube:kubeconfig
flux get kustomizations -A --watch
kubectl get pvc,replicationdestinations -A
```

Pending PVCs are expected while restores download. Do not remove `dataSourceRef` or
bypass startup guards to make an application Ready. To restore an older point, follow
[application recovery](rke2-operations.md#application-recovery) before startup.

Check LDAP users and groups, the Minecraft world and historical metrics, then run
`task volsync:replication-sync`.

On a surviving cluster after a cancelled uninstall, check application storage, then
release the backup hold with `task volsync:resume NODE=nas`.
