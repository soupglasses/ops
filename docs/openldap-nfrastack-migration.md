<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: 0BSD
-->

# OpenLDAP

OpenLDAP runs the maintained Nfrastack binaries directly as UID/GID
389 under restricted Pod Security. One-time preparation converts the repository's
standard configuration into persistent `cn=config`; normal starts need no root
initializer, custom image, or repeated data conversion.

Production resources are in [the application directory](../kubernetes/apps/identity/openldap/app),
with standard VolSync components selected by [its Flux configuration](../kubernetes/apps/identity/openldap/kustomize.yaml).

## Runtime contract

| Item | Configuration |
| --- | --- |
| Workload / Service | `identity/openldap` |
| Image | `docker.io/nfrastack/openldap:2.6-8.1.1` |
| Pinned index | `sha256:5e5c8fdd1d7e3a9623500839699b258d0569bf965528b85c682ec5d0902f5d6c` |
| Persistent volume | `openldap-directory` |
| Backup repository | `volsync-openldap-directory`, at the existing S3 backup endpoint |
| Persistent state | `/data/config` and `/data/db`; `db` also mounts at `/var/lib/openldap` |
| Native exports | `/data/backup/current/{config,directory}.ldif` |
| Recovery image | `/data/artifacts/nfrastack-openldap-amd64.tar`, checked by `SHA256SUMS` |
| Network endpoint | `ldaps://ldap.finnes.dev:636`, forwarded to container port 1636 |
| TLS | cert-manager Secret `openldap-tls`; TLS 1.2/1.3, hostname/CA verification |
| Cleartext LDAP | No port 389 listener; local administration uses the Unix socket |
| Renewal | UID/GID 389 sidecar reloads only the certificate/key attributes over LDAPI |

The sidecar mounts no directory/configuration PVC and has no Kubernetes API token.
The server's root filesystem is read-only; all containers drop capabilities and
forbid privilege escalation. Startup fails if restored configuration or the database
is absent. The certificate Secret is projected as a directory so renewal updates
reach the watcher.

Both configuration and data are backed up with mover UID/GID 389. `backup.sh`
serializes exports and publishes the complete pair atomically before the VolSync
copy trigger is released. LMDB gives the directory export a consistent transaction
view; this is not a claim that ordinary backups stop LDAP writes. Configuration
migrations must not overlap backups.

## Identity and application access

The `ldap-readers` group delegates selected user-profile and
group-membership reads to the existing `uid=auth,ou=system,dc=finnes,dc=dev` account.
It does not expose password hashes, OTP secrets, OAuth data, or write access.
Suffix-based searches remain supported through a narrow suffix-entry ACL.

New applications should use `entryUUID` as their stable identity key and `uid` for
human login names.

## Recovery

A clean rebuild needs this repository, the documented SOPS decryption key, the
restic repository password and S3 credentials/endpoint recoverable from the existing
cluster recovery material. Do not copy decrypted credentials into this repository or expose them in diagnostics.

Flux creates `openldap-directory` from `openldap-directory-dst` using the standard
VolSync volume-populator contract. Restore both `config/` and `db/`, including their
UID/GID 389 ownership. For a fresh PVC on an existing cluster, refresh the frozen RD
image through the repository helper:

```sh
NS=identity WORKLOAD=deployment/openldap FLUX_KS=openldap \
  scripts/volsync-restore.sh openldap-directory
```

Use the helper's recovery-point selection options for an older known-good snapshot;
see [the VolSync contract](../kubernetes/components/volsync/README.md). Validate LDAP
contents and binds after restoration. A Bound PVC is not proof of usable data.

If native import is needed, restore `backup/current/config.ldif` with `slapadd -n 0`
and `backup/current/directory.ldif` with `slapadd -n 1` into empty target directories,
using the pinned image and the same `/var/lib/openldap` database mount. Never import
into the only known-good copy.

The archived image is a standard Docker image archive for the cluster's amd64
architecture. Verify `SHA256SUMS`, load it with `docker load`, then publish it to a
reachable recovery registry or import it into the replacement node's runtime.
A mirrored single-platform manifest can have a different digest from the upstream
multi-platform index: pin the recovered manifest explicitly and validate it against
an isolated restored directory before use. The upstream source/build reference is
[nfrastack/container-openldap](https://github.com/nfrastack/container-openldap).
Refresh the archive and repeat recovery validation when changing the pinned image.

> [!NOTE]
> Backups from before the Nfrastack runtime are in the `volsync-openldap` repository and
> need the earlier image and configuration from Git history. Retiring them is tracked in
> [#138](https://github.com/soupglasses/ops/issues/138).

Administrator password rotation requires updating persisted `olcRootPW` as well as the
Kubernetes credential. Restarting the server does not rerun initialization. Use a reviewed maintenance operation
and take a fresh configuration/data backup afterward.
