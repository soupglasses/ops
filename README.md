<!--
SPDX-FileCopyrightText: 2025 Sofie <sofie+git@mailbox.org>

SPDX-License-Identifier: MIT
-->

# Home Operations

Infrastructure as code for my home cluster: a single RKE2 node, `nas`, on Ubuntu.

- [Bootstrap guide](docs/cluster-bootstrap.md)
- [Cluster operations](docs/rke2-operations.md)
- [Network topology](docs/network-topology.md) and [RouterOS operations](docs/routeros-bgp-config.md)
- [Host management](ansible/README.md)
- [Development](DEVELOPMENT.md)

Ansible looks after the host: its ZFS pool, RKE2 and the Cilium it ships with. Everything
running in the cluster comes from this repository through Flux. A MikroTik RB5009 routes
the home network and peers with Cilium over BGP to reach the LoadBalancer addresses.

## Getting started

```bash
mise install
task ansible:deps
task --list
```

Without mise's shell activation, prefix commands with `mise exec --`. Operator tasks need
the SOPS age identity and the kubeconfig in `.secure/`.

> [!IMPORTANT]
> The cluster must never hold the only copy of its age identity, RKE2 token, restic
> password or S3 credentials. Keep copies somewhere else.

## Verification

```bash
task check
task flate:test
task flate:diff BASE=origin/main
```

`task check` runs every pre-commit hook, and `flate:test` renders and validates all Flux
resources. `flate:diff` shows what a change does to the rendered manifests; add
`OUTPUT=html` for a browsable version. CI runs the same checks and attaches the diff to
each pull request.

After changing the RKE2 version, run `task schemas:update`.

## Recovery

The cluster can be rebuilt from this repository, the recovery keys and the off-cluster S3
backups. The [bootstrap guide](docs/cluster-bootstrap.md) has the details:

1. Install Ubuntu with OpenSSH and temporary passwordless sudo.
2. For an existing cluster, run `task rke2:uninstall NODE=nas` first.
3. Run `task rke2:bootstrap`. It asks before deleting old volumes. VolSync then restores
   application data from S3, and apps with missing data won't start.
4. Fetch access with `task kube:kubeconfig` and watch the apps come back:

   ```bash
   flux get kustomizations -A --watch
   ```

5. Check the restored contents of each application before removing rollback copies.

> [!WARNING]
> A backup job can succeed and still leave you with a backup that won't restore. Restore to
> new storage now and then and look at the contents; see the
> [VolSync restore procedure](kubernetes/components/volsync/README.md#recovery-from-the-backup-repository).
