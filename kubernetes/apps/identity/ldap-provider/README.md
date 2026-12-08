<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>
SPDX-License-Identifier: MIT
-->

# Directory identity APIs

Applications get three namespaced APIs for the directory: `GroupOfNames`, `ServiceAccount`
and `OAuth2Client`. They are Crossplane compositions on top of the
[LDAP provider](https://github.com/soupglasses/provider-ldap). Put each declaration next to
the application that uses it:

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

Names start with the namespace. Groups name a role as `<namespace>.<app>.<role>`.
Applications in `default` can leave the namespace out, as in `immich.user`, as long as the
name doesn't start with some other namespace. `task app:verify-render` checks all of this.

The namespace also has to opt in to the shared backend through its labels.

Groups go under `ou=groups` and service accounts under `ou=system`. Use `backendRef` or
`baseDN` to put them somewhere else. Changing a name or base renames the existing LDAP entry
rather than creating a new one.

## Groups

Git declares the group and its description. Who is in it, and who owns it, is managed in
Canaille. Every group also holds a disabled placeholder member, since LDAP won't allow an
empty group.

## Service accounts

Each service account gets a generated password in a Secret, named in `status.secretRef`.
That status only appears once LDAP holds the matching hash. Applications read the
`password` key.

To rotate the password, change `rotationID`. The system password policy applies unless
`passwordPolicyDN` names another one.

## OAuth clients

`OAuth2Client` registers a client in Canaille from `clientID` and `redirectURIs`. A
confidential client also needs `clientSecretRef`. A public client sets
`tokenEndpointAuthMethod: none`.

## Deleting

All three APIs take a `deletionPolicy`. With `Delete`, the default, removing the
declaration removes the LDAP entry. With `Orphan` the entry stays. A service account's
password Secret goes away in both cases.

The [identity tests](../../../../packages/identity-tests/README.md) run these compositions
against throwaway OpenLDAP and Canaille instances.
