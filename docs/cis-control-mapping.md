<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: 0BSD
-->

# CIS hardening and verification

This page maps the CIS control areas to what enforces them on `nas` and how you check
them. The host follows a CIS-derived Ubuntu baseline, and RKE2 runs with its `cis`
profile. It is a checklist for your own evidence. It does not mean Canonical has
certified the host.

| Control area | Enforced by | How to check |
| --- | --- | --- |
| Patch management | Unattended upgrades, with a nightly reboot only when an update needs one that Livepatch can't cover | Unattended-upgrades logs |
| Host access | Locked root password, key-only SSH without root login or forwarding | `sshd -T`, then a fresh automation login |
| Password policy | pwquality and conservative login defaults | The effective PAM and password policy |
| Mandatory access | AppArmor | `aa-status` |
| File integrity | Exception: no checksum scanner. One running on the host can be rewritten by the root access it watches, and the audit watches already record changes to the high-value files | `auditctl -l` |
| Audit | auditd with retained logs, failure actions and high-value watches | `auditctl -l` and a controlled event search |
| Kernel and network | Hardened sysctls with the exceptions Kubernetes, Cilium and ZFS need | `sysctl --system` against the managed file |
| Host firewall | The Flux-managed Cilium host policy, plus the nftables ruleset from `task ansible:firewall:configure` | `task ansible:firewall:verify`, Hubble verdicts and an external port scan |
| Kubernetes | RKE2 `profile: cis` and secrets encryption | An RKE2 CIS scan matching the installed release |

RouterOS is the perimeter firewall. The host policy only lets the trusted LAN and the
WireGuard network reach SSH and the RKE2 management ports.

## Keeping the evidence

1. After a recovery, run the RKE2 CIS scan and the host checks above, and archive the
   results with the restore evidence.
2. Run them again after every RKE2, kernel or Ubuntu upgrade.
3. Give any failed control an explicit exception with its reason, an owner and a review
   date.
