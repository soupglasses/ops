<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: 0BSD
-->

# Host management

Ansible configures the Ubuntu host `nas` and the RKE2 control plane. Flux owns everything
inside the cluster. `task --list` describes each entry point.

## Setup

Mise provides Python and the virtualenv. From the repository root:

```bash
mise exec -- task ansible:deps
```

The controller's SSH configuration must resolve `nas` to the host with a login that has
sudo access. Ansible does not manage that login; establish it on a new install through
the installer or console.

## Credentials

`ansible:check`, `ansible:apply` and `rke2:bootstrap` decrypt
`inventories/home/group_vars/all/secrets.sops.yaml` with the age key. Its keys are
`rke2_token`, `cilium_bgp_ipv4_password` and `cilium_bgp_ipv6_password`. The BGP
passwords must match the router's peer passwords; see
[RouterOS operations](../docs/routeros-bgp-config.md) to rotate them.

## Maintenance

- `ansible:apply` never changes the RKE2 version. Bump `rke2_version` and its checksum,
  then run `ansible:upgrade`, which backs up every application before restarting.
- `ansible:network` and `ansible:firewall:configure` can cut off SSH; run them with
  console access. Pass `-e initial_ansible_host=<address>` during the first network
  handoff instead of overriding `ansible_host`.
- The ZFS role imports the existing pool without mounting it and never creates or
  destroys a pool.

See the [bootstrap guide](../docs/cluster-bootstrap.md) for a new host.
