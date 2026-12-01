<!--
SPDX-FileCopyrightText: 2025 Sofie <sofie+git@mailbox.org>

SPDX-License-Identifier: MIT
-->

# Home Operations

Home infrastructure: a single-node RKE2 cluster on an Ansible-managed Ubuntu host,
with workloads applied by Flux from this repository. A MikroTik router peers with
Cilium over BGP and forwards public traffic to the LoadBalancer VIP; see
[network topology](docs/network-topology.md).

## Getting started

```bash
mise install
mise exec -- task ansible:deps
mise exec -- task --list
```

Place the SOPS age identity and kubeconfig in `.secure/` from an independent recovery
copy; `task kube:kubeconfig` fetches a fresh kubeconfig. Never treat the cluster as the
only copy of its age identity, RKE2 token, restic password or S3 credentials.

Before committing, run `task flate:test`, inspect `task flate:diff BASE=origin/main`,
and run `task check` for the pre-commit hooks. After changing the RKE2 version, run
`task schemas:update`.

## Operations

- [Host management](ansible/README.md) and [cluster operations](docs/rke2-operations.md)
- [Rebuild the cluster from S3 backups](docs/cluster-bootstrap.md)
- [VolSync backups and restores](kubernetes/components/volsync/README.md)

`task volsync:restic APP=<app> -- snapshots` runs restic against an application's
repository with the shared backup credentials from `flux-system/cluster-secrets`.
