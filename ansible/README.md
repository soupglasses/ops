<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: 0BSD
-->

# Host management

Ansible manages the Ubuntu host `nas`. Run everything through `task ansible:*` from the
repository root.

`site.yml` converges the CIS-oriented baseline, ZFS, the NFS media share, the NVIDIA
driver and RKE2. Networking, the host firewall, RKE2 upgrades and the Flux handoff each have
their own playbook.

## Before you start

Your SSH configuration must resolve `nas` to the host, with an account that has sudo and
its key. `known_hosts` needs a verified key for every address you connect to. Ansible
doesn't create a login of its own, so on a fresh OS set one up through the installer or
the console first.

## Credentials

`inventories/home/group_vars/all/secrets.sops.yaml` holds `rke2_token`,
`cilium_bgp_ipv4_password` and `cilium_bgp_ipv6_password`. These tasks decrypt secrets and
need the age identity:

- `ansible:check` and `ansible:apply`
- `rke2:bootstrap`, on a stopped host
- `ansible:bootstrap-flux`, which decrypts the Flux credentials

To run `site.yml` by hand, set `ANSIBLE_VARS_ENABLED=host_group_vars,community.sops.sops`.

The BGP passwords end up in the `cilium-bgp-ipv4-auth` and `cilium-bgp-ipv6-auth` Secrets
in `kube-system`, and must match the RouterOS peers. To rotate them, follow
[RouterOS operations](../docs/routeros-bgp-config.md).

## Changing the host

```bash
task ansible:check
task ansible:apply
```

> [!WARNING]
> `ansible:apply` restarts RKE2 when its configuration changes. Read the check output
> first.

`ansible:apply` leaves networking, the router and the host firewall alone. It also refuses
to change the installed RKE2 version. Upgrades go through `ansible:upgrade`, which wants
you to confirm both preconditions:

```bash
task ansible:upgrade -- -e rke2_recovery_verified=true -e rke2_upgrade_reviewed=true
```

Change networking from a console. For the first handoff from the installer's address, run:

```bash
task ansible:network -- -e initial_ansible_host=172.21.71.254
```

Don't override `ansible_host` instead. The play needs `initial_ansible_host` to reconnect
at the final address.

The ZFS role imports the existing pool without mounting old datasets. It never destroys a
pool or adopts old PVC datasets. Installing the NVIDIA Container Toolkit restarts RKE2 so it
registers the `nvidia` runtime.

## See also

- [Bootstrap guide](../docs/cluster-bootstrap.md)
- [Cluster operations](../docs/rke2-operations.md)
- [CIS control mapping](../docs/cis-control-mapping.md)
