<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: 0BSD
-->

# ZFS pool rebuild and clone maintenance

VolSync restic backups in S3 are the recovery path for backed-up applications. The
legacy `pvc-*` datasets at the pool root are never adopted into the cluster.

## Rebuild the pool as RAIDZ2

The imported pool is RAIDZ1, which cannot be converted in place. Destroy it only
after every required S3 repository has restored into a fresh PVC with validated
application contents, the recovery keys are held off-cluster, and the owner has
approved the destruction.

1. Stop RKE2 and record `zpool status -P zfspool` and
   `zfs list -r -t filesystem,snapshot zfspool`.
2. Destroy the pool and clear only the verified data disks.
3. Create `zfspool` as RAIDZ2 with `ashift=12` on by-id paths, with
   `compression=zstd`, `atime=off` and `xattr=sa`.
4. Run `task ansible:apply` to create `zfspool/k8s` and enable import, ZED and scrubs,
   then rebuild with the [bootstrap guide](cluster-bootstrap.md).
5. Validate application contents again, and test a snapshot restore into a second PVC
   on both the `Delete` and `Retain` StorageClasses.

## Clones left by snapshot restores

OpenEBS does not promote the clones a snapshot restore creates, so ZFS refuses to
delete a retired restore source while the live PVC depends on it, and OpenEBS retries
the deletion. Inspect the PVC's dataset without changing it:

```bash
task volsync:zfs-inspect -- victoria-metrics --namespace monitoring
```

A dataset with no origin needs nothing. For an empty retired source, promote the
clone with the GUID and origin that inspection printed:

```bash
task volsync:zfs-promote -- victoria-metrics --namespace monitoring \
  --expect-guid GUID --expect-origin POOL/DATASET@SNAPSHOT --verified-recovery
```

The task refuses data-bearing origins and unfamiliar layouts; review those by hand
with [`zfs promote`](https://openzfs.github.io/openzfs-docs/man/master/8/zfs-promote.8.html).
Never use `zfs destroy -R` or remove finalizers to get past the dependency.
