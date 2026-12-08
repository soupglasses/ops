<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: 0BSD
-->

# OpenLDAP

OpenLDAP holds the `dc=finnes,dc=dev` directory: users, groups, service accounts and
Canaille's OAuth data. Pods in the cluster reach it at `ldaps://ldap.finnes.dev`, which
CoreDNS points at the Service. Its base entries are declared in
[LDAP system users](../ldap-system-users/README.md).

The server only starts on a restored directory. Its configuration lives in `cn=config` on
the volume. Each start applies the schema and access rules from this folder to it, and
every other setting stays as it was restored.

## Reading the directory

Members of the `ldap-readers` group can read user profiles, group membership and the
`entryUUID` of both. They can't read password hashes, OTP secrets or OAuth data, and can't
write. `uid=auth,ou=system,dc=finnes,dc=dev` is a member. Git doesn't declare the group or
its members, so only a restore brings them back.

Applications should key users on `entryUUID` and use `uid` as the login name.

## Backups

The volume is backed up with the [VolSync component](../../../components/volsync/README.md).
Before each snapshot, `backup.sh` exports the configuration and the directory to
`backup/current/config.ldif` and `backup/current/directory.ldif`. Every snapshot holds those
exports next to the database files.

## Restoring

Follow the [VolSync recovery steps](../../../components/volsync/README.md#recovery-from-the-backup-repository).
The PVC, Deployment and Flux Kustomization have different names, so pass the last two to
the script through the environment:

```sh
WORKLOAD=deployment/openldap FLUX_KS=openldap \
  task volsync:restore APP=openldap-directory NS=identity VERIFY_COMMAND="$RECOVERY_CHECK"
```

The check should bind and find a known entry. A Bound PVC or a running pod doesn't show
the data is usable.

Restore OpenLDAP before the LDAP provider reconciles, as described in
[LDAP system users](../ldap-system-users/README.md#recovery).

If the database files are unusable, rebuild them from the LDIF exports:

1. Start from empty configuration and database directories, using the pinned image as
   UID/GID 389.
2. Mount the database directory at `/var/lib/openldap`, as the Deployment does.
3. Import the configuration with `slapadd -n 0 -F <config> -l config.ldif`.
4. Import the directory with `slapadd -n 1 -F <config> -l directory.ldif`.

> [!CAUTION]
> Never import into the only known-good copy. Work on a separate volume and switch over once
> the import checks out.

## Recovery image

The volume holds an export of the pinned image for amd64 in
`artifacts/nfrastack-openldap-amd64.tar`, with its checksum in `artifacts/SHA256SUMS`. Use
it when the image can't be pulled:

1. Restore `artifacts/` from the backup repository.
2. Check the archive against `SHA256SUMS`. The file names it by its path on the volume,
   so run `sha256sum -c SHA256SUMS` only with the archive at `/data/artifacts/`, and
   compare the hash by hand anywhere else.
3. Load it with `docker load`, then push it to a registry the node can reach, or import it
   into the node's container runtime.
4. Pin the digest you pushed. A single-platform copy can have a different digest from the
   upstream multi-platform index.
5. Test it against a restored copy of the directory before production uses it.

When you change the image pin, replace the archive and its checksum, then repeat the test.

## Rotating the root password

The password of `cn=admin,dc=finnes,dc=dev` is stored twice: as `olcRootPW` in the stored
configuration, and in the `openldap` Secret, where Canaille reads `LDAP_ROOT_PASSWORD` and
the LDAP provider reads `connection.yaml`. The server never reads the Secret, and the
running server only accepts TLS changes to its configuration. Change `olcRootPW` offline:

1. Take a backup with `task volsync:replication-sync -- --namespace identity`.
2. Suspend the `openldap` Kustomization and scale the Deployment to zero.
3. Hash the new password with `slappasswd`.
4. In a pod with the pinned image and the volume mounted the way the
   `reconcile-directory-policy` init container mounts it, run `slapmodify -F /data/config
   -n 0` to replace `olcRootPW` on `olcDatabase={1}mdb,cn=config`.
5. Put the new password in both keys of the `openldap` Secret and commit it.
6. Resume the Kustomization.
7. Canaille reads the password only at start, so restart it with
   `kubectl -n identity rollout restart deployment/canaille`.
8. Check that Canaille and the LDAP provider can bind.
9. Take another backup.

## References

- [nfrastack/container-openldap](https://github.com/nfrastack/container-openldap)
- [OpenLDAP administrator's guide](https://www.openldap.org/doc/admin26/)
