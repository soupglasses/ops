<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>
SPDX-License-Identifier: MIT
-->

# Directory identity APIs

The native [LDAP provider](https://github.com/soupglasses/provider-ldap) reconciles
LDAP entries; the compositions here add our directory defaults and Canaille's OAuth
schema. Keep declarations beside their application:

```yaml
apiVersion: ops.finnes.dev/v1alpha1
kind: GroupOfNames
metadata:
  name: jellyfin-users
  namespace: media
spec:
  cn: media.jellyfin.user
---
apiVersion: ops.finnes.dev/v1alpha1
kind: ServiceAccount
metadata:
  name: jellyfin-bind
  namespace: media
spec:
  cn: media.jellyfin
```

Names a role as `<namespace>.<app>.<role>`. Applications in `default` may leave out the
namespace, as in `immich.user`, as long as the name does not start with another
namespace. A namespace must opt into the `directory` backend through its labels.

Canaille owns human membership. A new group holds only a disabled placeholder member,
because LDAP requires one, and reconciliation never touches other members.

A ServiceAccount generates a password into a composed Secret: applications read its
`password` key, and `status.secretRef` is set only after LDAP holds the matching hash.
Change `rotationID` to rotate it.

`OAuth2Client` registers a Canaille client. Public clients set
`tokenEndpointAuthMethod: none`; confidential ones pass `clientSecretRef`.

`deletionPolicy: Delete`, the default, removes the LDAP object with its declaration;
`Orphan` keeps it. [Identity tests](../../../../packages/identity-tests/README.md)
exercise the compositions against disposable OpenLDAP and Canaille.
