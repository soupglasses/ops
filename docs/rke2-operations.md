<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: 0BSD
-->

# RKE2 cluster operations

The cluster is one Ubuntu server, so maintenance and reboots cause downtime.

- Ansible owns the host: accounts, security baseline, networking, ZFS and the pinned RKE2.
- RKE2 owns etcd, containerd, Cilium, CoreDNS, metrics-server and the snapshot controller.
- Flux owns applications, OpenEBS, VolSync, Gateway API CRDs, BGP advertisements and
  network policies.
- RouterOS owns VLANs, routing, BGP peers, the perimeter firewall and WireGuard.

Do not install a second Cilium, CoreDNS or snapshot controller through Flux. Keeping
RKE2's bundled chart gives one owner and brings networking up before Flux starts.
Ansible disables RKE2's ingress controller and its `rke2-gateway-api-crd` chart: RKE2
otherwise installs Traefik and takes Helm ownership of the Gateway API CRDs that Flux
declares. If the bundled `safe-upgrades.gateway.networking.k8s.io` admission policy is
still present, remove it before reconciling `network/gateway-api-crds`.

## Kubernetes access

The API is `https://k8s.home.finnes.dev:6443`, reachable from the home network or VPN.

```bash
mise exec -- task kube:kubeconfig
```

The task fetches the administrator configuration over SSH to `nas` and replaces
`.secure/kubeconfig` after checking it works. Repeat it after a rebuild.

## Flux bootstrap

`task rke2:bootstrap` installs Flux. To do it by hand on a running control plane, with
the SOPS age identity available:

```bash
task flux:install
task flux:bootstrap:import-secrets
task flux:bootstrap
```

## Application recovery

Recover infrastructure before applications, and LDAP before its consumers. A
successful VolSync run can still restore an empty volume, so check snapshot history
and application contents, not mover status.

To restore an older recovery point, keep the ReplicationSource paused and set the
timestamp before the ReplicationDestination is first created, in the application's
`app/kustomization.yaml`:

```yaml
patches:
  - target:
      kind: ReplicationDestination
    patch: |-
      - op: add
        path: /spec/restic/restoreAsOf
        value: "2026-09-26T16:47:00Z"
```

Existing destinations do not pick this up; use a fresh destination and PVC. Remove the
patch and resume backups after accepting the restored contents. Before restoring
history older than the monitoring retention, raise that retention first.

## Host firewall

The Flux host policy in `network/cilium-host-policy` is suspended in Git while the
live `rke2-host-ingress` policy stays enforced. Before experimenting with it, save the
live policy and arm a timed restore from a root shell on `nas`, with console access:

```bash
KUBECTL="/var/lib/rancher/rke2/bin/kubectl --kubeconfig /etc/rancher/rke2/rke2.yaml"
umask 077
$KUBECTL get ciliumclusterwidenetworkpolicy/rke2-host-ingress -o yaml > /root/rke2-host-ingress.yaml
systemd-run --unit=rke2-host-policy-rollback --on-active=5m $KUBECTL apply -f /root/rke2-host-ingress.yaml
```

Suspend `flux-system`, `cluster-apps` and `network/cilium-host-policy` first so Flux
does not overwrite the restore. Once fresh SSH, API and BGP connections work over both
address families, stop `rke2-host-policy-rollback.timer`.

## Maintenance

Preview host changes with `task ansible:check` before `task ansible:apply`. Security
updates install automatically but never reboot.

To upgrade RKE2, update `rke2_version` and `rke2_tarball_sha256` together (Renovate
does both), read the release's RKE2 and Kubernetes upgrade notes, and check the
bundled Cilium against its [upgrade guide](https://docs.cilium.io/en/stable/operations/upgrade/).
Kubernetes and Cilium each advance one minor version at a time. Then run:

```bash
task ansible:upgrade
```

The upgrade backs up applications through VolSync, cordons the node, installs the
release, restarts RKE2 and uncordons once the node is Ready. It does not drain the
only node. There is no rollback: never downgrade binaries against an upgraded
datastore; rebuild with the [bootstrap guide](cluster-bootstrap.md) instead.
