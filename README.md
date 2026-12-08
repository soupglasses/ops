<!--
SPDX-FileCopyrightText: 2025 Sofie <sofie+git@mailbox.org>

SPDX-License-Identifier: MIT
-->

# Home Operations

Home infrastructure for a single-node RKE2 cluster, `nas`. Ansible manages the Ubuntu host,
its ZFS pool and RKE2 with its bundled Cilium; Flux manages everything running in the
cluster from this repository. A MikroTik RB5009 routes the home network and peers with
Cilium over BGP to reach LoadBalancer addresses; see
[network topology](docs/network-topology.md) and
[RouterOS operations](docs/routeros-bgp-config.md).

## Getting started

Install the tools and Ansible's dependencies, then list the tasks:

```bash
mise install
task ansible:deps
task --list
```

Without mise's shell activation, prefix commands with `mise exec --`. Operator access needs
the existing SOPS age identity and kubeconfig in `.secure/`.

> [!IMPORTANT]
> Never treat the cluster as the only copy of its age identity, RKE2 token, restic password
> or S3 credentials. Keep independent copies.

## Validating changes

`task check` runs every pre-commit check, and `task flate:test` renders and validates all
Flux resources. Review rendered changes with `task flate:diff BASE=origin/main`; add
`OUTPUT=html` for a browsable diff. CI runs the same checks and attaches the diff to each
pull request. After changing the RKE2 version, run `task schemas:update`.

## Recovery

The cluster can be rebuilt from this repository, the independently held recovery keys and
the off-cluster S3 backups. Follow the [bootstrap guide](docs/cluster-bootstrap.md):

1. Install Ubuntu with OpenSSH and temporary passwordless sudo.
2. For an existing cluster, run `task rke2:uninstall NODE=nas`. Then run
   `task rke2:bootstrap`, which asks before deleting old volumes. VolSync then restores
   application data from S3, and missing data blocks startup.
3. Fetch access with `task kube:kubeconfig` and watch applications recover with
   `flux get kustomizations -A --watch`.
4. Validate restored application contents before removing rollback copies.

> [!WARNING]
> A successful backup is not proof of recovery. Periodically restore to new storage and
> check the application's contents; see the
> [VolSync restore procedure](kubernetes/components/volsync/README.md#recovery-from-the-backup-repository).
