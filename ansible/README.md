<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: 0BSD
-->

# Host management

Ansible manages the Ubuntu host `nas`. `site.yml` converges its CIS-oriented baseline, ZFS,
NFS media storage, the NVIDIA driver and RKE2. Networking, the host firewall, RKE2 upgrades
and the Flux handoff have their own playbooks. Run them through `task ansible:*` from the
repository root.

The controller's SSH configuration must resolve `nas` to the host, an account with sudo
access and its key, and `known_hosts` must hold a verified key for every address used.
Ansible creates no login of its own. On a replacement OS, set up that login through the
installer or console first.

## Credentials

`inventories/home/group_vars/all/secrets.sops.yaml` holds `rke2_token`,
`cilium_bgp_ipv4_password` and `cilium_bgp_ipv6_password`. `ansible:check`,
`ansible:apply` and the cold path of `rke2:bootstrap` decrypt it, and need the existing age
identity. `ansible:bootstrap-flux` also decrypts the Flux credentials, so it needs the age
identity too. To run `site.yml` directly, set
`ANSIBLE_VARS_ENABLED=host_group_vars,community.sops.sops`.

The BGP passwords become the `cilium-bgp-ipv4-auth` and `cilium-bgp-ipv6-auth` Secrets in
`kube-system` and must match the RouterOS peers. Rotate them with the procedure in
[RouterOS operations](../docs/routeros-bgp-config.md).

## Changing the host

> [!WARNING]
> `ansible:apply` restarts RKE2 when its configuration changes. Run `ansible:check` first.

`ansible:apply` does not touch networking, router configuration or the host firewall, and
refuses to change the installed RKE2 version. Upgrade RKE2 with `ansible:upgrade`, which
requires `-e rke2_recovery_verified=true -e rke2_upgrade_reviewed=true`.

Change networking from a console. For the first handoff from the installer's address, pass
`-- -e initial_ansible_host=172.21.71.254` to `ansible:network`, never an `ansible_host`
override, so the play reconnects at the final address.

The ZFS role imports the existing pool without mounting old datasets and never destroys a
pool or adopts old PVC datasets. Installing the NVIDIA Container Toolkit restarts RKE2 to
register the `nvidia` runtime.

See the [bootstrap guide](../docs/cluster-bootstrap.md) and
[cluster operations](../docs/rke2-operations.md); the OS controls are mapped in
[the CIS mapping](../docs/cis-control-mapping.md).
