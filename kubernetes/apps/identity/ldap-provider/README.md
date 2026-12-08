<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>
SPDX-License-Identifier: MIT
-->

# Directory identity APIs

These Crossplane compositions, built on the
[LDAP provider](https://github.com/soupglasses/provider-ldap), give applications three
namespaced APIs for the directory: `GroupOfNames`, `ServiceAccount` and `OAuth2Client`.
Keep each declaration beside its application:

```yaml
apiVersion: ops.finnes.dev/v1alpha1
kind: GroupOfNames
metadata:
  name: jellyfin-users
  namespace: media
spec:
  cn: media.jellyfin.user
  description: Users permitted to sign in to Jellyfin
---
apiVersion: ops.finnes.dev/v1alpha1
kind: ServiceAccount
metadata:
  name: jellyfin-bind
  namespace: media
spec:
  cn: media.jellyfin
```

## Naming

Names start with the namespace, and groups name a role as `<namespace>.<app>.<role>`.
Applications in `default` may leave out the namespace, as in `immich.user`, as long as the
name does not start with another namespace. `task app:verify-render` checks these rules.
A namespace must opt in to the shared backend through its labels.

Groups go under `ou=groups` and service accounts under `ou=system`. `backendRef` and
`baseDN` select another backend or base, and changing a name or base renames the same
LDAP entry.

## Groups

Canaille owns human members and owners; Git declares only the group and its description.
Each group carries a disabled placeholder member, because LDAP requires at least one.

## Service accounts

A service account gets a generated password in a Secret named by `status.secretRef`,
published only after LDAP holds the matching hash. Applications read its `password` key.
Change `rotationID` to rotate the password. The system password policy applies unless
`passwordPolicyDN` names another.

## OAuth clients

`OAuth2Client` registers a Canaille client with `clientID` and `redirectURIs`, and a
`clientSecretRef` for a confidential client. A public client sets
`tokenEndpointAuthMethod: none`.

## Deletion

All three APIs take `deletionPolicy: Delete`, the default, or `Orphan`, which keeps the
LDAP entry when the declaration is removed. A service account's password Secret is
deleted either way.

[Identity tests](../../../../packages/identity-tests/README.md) exercise the compositions
against disposable OpenLDAP and Canaille instances.
