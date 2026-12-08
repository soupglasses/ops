<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: 0BSD
-->

# LDAP system users

This app declares the base of the directory: its organizational units, password policies,
the `admin` and `auth` accounts, the `admin` group, and the disabled `group-placeholder`
user that every group lists so it is never empty. The
[LDAP provider](https://github.com/soupglasses/provider-ldap) writes them to
[OpenLDAP](../openldap/README.md) as the root DN. Applications declare their own groups and
accounts through the [directory identity APIs](../ldap-provider/README.md).

## What Git owns

These entries can create and update LDAP objects, but never delete them. When you remove one
from Git, its object stays in the directory until you delete it by hand.

Every attribute an entry lists belongs to Git, and a change made elsewhere is put back on
the next reconcile. Attributes it leaves out, such as photos and profile fields set in
Canaille, are kept. Members of the `admin` group are managed in Canaille.

The passwords of `uid=admin` and `uid=auth` are hashes in the `ldap-admin-credentials`
Secret, in `admin_password_hash` and `admin_user_password_hash`. A password changed in
Canaille is reset to that hash, so change it in the Secret.

## Recovery

Restore [OpenLDAP](../openldap/README.md#restoring) before this app reconciles. Flux waits
for OpenLDAP to be ready, and OpenLDAP won't start without restored data. The provider then
takes over the restored entries by their DN and resets the attributes Git owns. Only
entries missing from the backup are created again.

> [!WARNING]
> Never build a fresh directory from Git over the only copy of the real one. The
> declarations here recreate the structure and the system accounts, without users, groups
> or OAuth data.

The full order for a rebuilt cluster is in
[application recovery](../../../../docs/rke2-operations.md#application-recovery).
