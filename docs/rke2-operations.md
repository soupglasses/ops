<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: 0BSD
-->

# RKE2 cluster operations

The cluster is a single RKE2 server, `nas`. Any maintenance or reboot takes everything
down for its duration. This page covers day-to-day access, staged application recovery,
the host firewall and upgrades. To rebuild the cluster from scratch, follow the
[bootstrap guide](cluster-bootstrap.md).

- [Who owns what](#who-owns-what)
- [Kubernetes access](#kubernetes-access)
- [Recovery material](#recovery-material)
- [Flux bootstrap](#flux-bootstrap)
- [Application recovery](#application-recovery)
- [Host firewall](#host-firewall)
- [Nightly updates](#nightly-updates)
- [Upgrading RKE2](#upgrading-rke2)

## Who owns what

| Owner | Configuration |
| --- | --- |
| Ansible | Host accounts, security baseline, networking, ZFS, the RKE2 install |
| RKE2 | etcd, containerd, Cilium, CoreDNS, metrics-server, the snapshot controller and its CRDs |
| Flux | Applications, OpenEBS, VolSync, Gateway API, BGP advertisements and network policies |
| RouterOS | VLANs, routing, BGP peers, the perimeter firewall and WireGuard |

> [!WARNING]
> Don't install a second Cilium, CoreDNS or snapshot controller through Flux. RKE2 owns
> them, and installing another release doesn't move that ownership safely.

Change Cilium's settings in the `rke2` role's `HelmChartConfig` template, and CoreDNS's in
`kubernetes/bootstrap/helmchartconfig.yaml`. The host role installs both.

## Kubernetes access

Fetch the administrator kubeconfig into `.secure/kubeconfig`, which mise selects for you:

```bash
task kube:kubeconfig
kubectl get pods -A
```

The task checks API access before it replaces the file, and keeps a backup of the old
one. Run it again after a rebuild to pick up the new CA and client certificate. For a
credential you were given separately, use
`mise exec -- env KUBECONFIG=<path> kubectl ...`.

The API is at `https://k8s.home.finnes.dev:6443` and only answers from the home network
or the VPN. A name has to be in `rke2_tls_sans` before clients can use it.

Ansible and the kubeconfig task reach the host as `nas` through your SSH configuration.
Point its `HostName` at the node's IP address so access survives a DNS outage.

## Recovery material

> [!IMPORTANT]
> Keep these off the cluster, and check during recovery drills that you can still fetch
> them:
>
> - An independent human login, console access and the verified SSH host keys.
> - Router administrator access and repository access.
> - The SOPS age identities, restic passwords, S3 endpoints and credentials, and the
>   original RKE2 server token.
> - A copy of the repository, and the sources of the pinned release, images and charts.

There is no etcd backup. Application data is protected by the off-cluster VolSync
backups, and a broken control plane is replaced with a
[clean rebuild](cluster-bootstrap.md).

## Flux bootstrap

Bootstrap normally hands over to Flux for you. To do it by hand, with the age identity
available to SOPS, run:

```bash
task ansible:verify
task flux:install
task flux:bootstrap:import-secrets
task flux:bootstrap
```

The import streams the encrypted Flux Git credential and the SOPS age key into
`flux-system` over SSH. Keep shell tracing off while it runs. Both imports must report
created, configured or unchanged before you run `flux:bootstrap`.

## Application recovery

Use this order when you need to choose the recovery point for each application, for
example to restore something older than the latest backup on a fresh cluster. For a single
PVC on a running cluster, the [VolSync restore tasks](../kubernetes/components/volsync/README.md#recovery-from-the-backup-repository)
are simpler.

Recover the infrastructure before the applications, and LDAP before the applications that
use it. To hold an application back, suspend its Kustomization in Git. A live
`flux resume` can't override a suspension declared in Git.

1. Check Flux, OpenEBS and VolSync, then dual-stack BGP and the VIP routes with
   [the router checks](routeros-bgp-config.md#verification).
2. List each application's off-cluster snapshots and pick a known-good one. A missing
   backup, a listing error or the wrong repository stops the recovery.
3. For each application, commit its writer stopped and its ReplicationSource paused
   (`spec.paused: true` through the application's Kustomize patch) before you lift the
   Kustomization suspension. Scale a Deployment to `0`, or set `spec.suspend: true` on a
   HelmRelease. Remove its readiness health checks while the writer is stopped.
4. Reconcile the ReplicationDestination and the PVC. To restore an older point, set
   `restoreAsOf` before the first restore. Check the restored files from a throwaway pod
   with the application's UID and GID.
5. Start the application and check its contents through the application itself: for
   OpenLDAP the DNs, schema and logins, before you enable Canaille and LDAP provisioning;
   for Minecraft the world, player data and voice chat.
6. Put the health checks and backup schedule back in Git. Take a backup, restore it into
   a throwaway PVC, and also restore an older point. Record the content checks, how long
   recovery took and the backup timestamps.
7. Remove the throwaway pods, PVCs and other resources. Keep the rollback snapshots until
   the contents check out.

> [!WARNING]
> VolSync reports success when it restores an empty volume. Look at the snapshot history
> and the application's contents, not only the mover status. OpenLDAP and Minecraft
> refuse to start without their data; don't work around that.

If the pool runs out of room for a restore, add storage. Don't delete other datasets to
make space.

For a new application, create and check its first data, back it up to its own restic
repository, and only then add the restore-on-create component.

## Host firewall

Flux manages the `rke2-host-ingress` host policy through the `network/cilium-host-policy`
Kustomization. After a policy change, run this from a management address that reaches
`nas` over both IPv4 and IPv6:

```bash
task ansible:firewall:verify
```

> [!CAUTION]
> A bad host policy can lock you out of SSH and the API. Keep the policy installed and
> enforcing during recovery. To undo a change, apply a saved copy; never delete the
> policy to get back in.
> Cilium's endpoint audit mode is temporary: an agent restart turns enforcement back on.

To experiment with the policy safely:

1. Check that fresh SSH and API connections work over both address families.
2. From a root shell on `nas`, save the working policy. The file holds configuration, not
   secrets, but keep it root-only.

   ```bash
   export KUBECONFIG=/etc/rancher/rke2/rke2.yaml
   KUBECTL=/var/lib/rancher/rke2/bin/kubectl
   umask 077
   $KUBECTL get ciliumclusterwidenetworkpolicy/rke2-host-ingress -o json |
     python3 -c '
   import json, sys
   policy = json.load(sys.stdin)
   checkpoint = {key: policy[key] for key in ("apiVersion", "kind", "spec")}
   checkpoint["metadata"] = {"name": policy["metadata"]["name"]}
   json.dump(checkpoint, sys.stdout)
   ' > /root/rke2-host-ingress.before.json
   chmod 600 /root/rke2-host-ingress.before.json
   ```

3. Suspend the parent Kustomizations and the policy's own, so Flux doesn't replace the
   saved copy while you recover:

   ```bash
   $KUBECTL -n flux-system patch kustomization flux-system --type=merge \
     -p '{"spec":{"suspend":true}}'
   $KUBECTL -n flux-system patch kustomization cluster-apps --type=merge \
     -p '{"spec":{"suspend":true}}'
   $KUBECTL -n network patch kustomization cilium-host-policy --type=merge \
     -p '{"spec":{"suspend":true}}'
   ```

4. When working remotely, arm a timed rollback before you change anything:

   ```bash
   systemd-run --unit=rke2-host-policy-rollback --on-active=5m \
     "$KUBECTL" --kubeconfig /etc/rancher/rke2/rke2.yaml \
     apply -f /root/rke2-host-ingress.before.json
   ```

5. Make the change. If you lose access, let the timer restore the saved policy, or apply
   it from the physical console:

   ```bash
   /var/lib/rancher/rke2/bin/kubectl --kubeconfig /etc/rancher/rke2/rke2.yaml \
     apply -f /root/rke2-host-ingress.before.json
   ```

6. Check fresh IPv4 and IPv6 SSH and API connections, BGP and application traffic, then
   cancel the timer with `systemctl stop rke2-host-policy-rollback.timer`.
7. Fix the policy in Git and keep the suspensions until the fix is reviewed. Then resume
   the Kustomizations and repeat the checks.

## Nightly updates

Unattended upgrades install security and stable updates every night. A later nightly
check reboots the host when an update needs it and Livepatch can't cover it. Both times
are in the [`os_hardening` defaults](../ansible/roles/os_hardening/defaults/main.yml).
On shutdown, kubelet stops ordinary workloads first and the control plane last, within the
`rke2_shutdown_grace_period_*` limits in the inventory.

Preview host changes with `task ansible:check` before you apply them.

## Upgrading RKE2

Merging a new `rke2_version` and `rke2_tarball_sha256` doesn't touch the installed node.
The upgrade is a maintenance window with API and network downtime, so keep console access
throughout and don't run anything else that changes Cilium at the same time.

1. Read the target release's RKE2 and Kubernetes urgent upgrade notes. Follow the
   [RKE2 manual upgrade guide](https://docs.rke2.io/upgrades/manual) and move one
   Kubernetes minor at a time.
2. Check the bundled Cilium version, its chart value changes, deprecated APIs and the
   Kubernetes compatibility matrix. A grouped Renovate proposal doesn't prove they work
   together.
3. Check that application backups restore and that you hold the recovery keys.
4. If the bundled Cilium version changes, also do the [Cilium checks](#cilium-checks).
5. Run the upgrade and verify the host firewall:

   ```bash
   task ansible:upgrade -- -e rke2_recovery_verified=true -e rke2_upgrade_reviewed=true
   task ansible:firewall:verify
   ```

6. Afterwards, check Cilium and BGP, DNS, application contents and public TCP and UDP.

The playbook refuses an unhealthy node, an existing cordon, a downgrade or a skipped
minor. It verifies the release and takes fresh backups before it cordons and restarts the
node. It doesn't drain the only node. If the release is already installed, it only runs
the Cilium and host checks.

### Cilium checks

Follow Cilium's [upgrade guide](https://docs.cilium.io/en/stable/operations/upgrade/):

1. Move one Cilium minor at a time, reaching the latest patch of the current minor before
   crossing to the next. Pick an intermediate RKE2 release that carries that patch if you
   need one. Never replace RKE2's managed Cilium release.
2. Read the version-specific notes. Keep the `HelmChartConfig` settings, including
   dual-stack routing, BGP and the host firewall. Check `upgradeCompatibility` for the
   originally installed Cilium minor, and make any value change through the host
   configuration before the window.
3. Run the target version's preflight check with the real API endpoint and kube-proxy
   replacement settings. Wait for the preflight DaemonSet and the policy-validation
   Deployment to become ready, and check that the target images RKE2 mirrors can be
   pulled. Then remove all preflight resources.
4. Add `-e rke2_cilium_preflight_verified=true` to the upgrade command.

### If the upgrade fails

There is no automatic rollback.

- If the network rollout fails, the playbook tries to cordon the node again and stops.
  When SSH or the API is gone, cordon it from the console.
- If host verification fails, the node is already uncordoned. Inspect it yourself.
- If the upgrade was interrupted, check `systemctl status rke2-server` and
  `kubectl get node nas`, finish the restart and the checks, then uncordon deliberately.

> [!CAUTION]
> Never downgrade the binaries against an upgraded datastore. If you can't move forward,
> do a [clean rebuild](cluster-bootstrap.md) with compatible versions and checked
> application backups.

## References

- [RKE2 manual upgrades](https://docs.rke2.io/upgrades/manual)
- [Cilium upgrade guide](https://docs.cilium.io/en/stable/operations/upgrade/)
- [Cilium host firewall](https://docs.cilium.io/en/stable/security/host-firewall/)
- [Dependency updates](dependency-updates.md), for reviewing the Renovate proposals
