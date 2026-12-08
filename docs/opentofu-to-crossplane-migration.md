<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>
SPDX-License-Identifier: MIT
-->

# Directory ownership

Crossplane's Upjet LDAP provider owns the directory foundation. Upjet embeds the LDAP Terraform provider SDK as a Go library; it does not invoke
OpenTofu or require a state directory. Generated provider files remain generated.

## Configuration

The Flux Kustomization `identity/ldap-system-users` keeps its name so Canaille's
existing dependency remains valid. Its application directory contains:

- `providerconfig.yaml`: identity-local `ProviderConfig/directory-admin`, verified
  LDAPS, using the existing `identity/openldap` Secret's `LDAP_ROOT_PASSWORD`.
- `entries.yaml`: 14 entries adopted by their existing DNs, with
  `[Observe, Create, Update]` management policies. Deleting these Kubernetes
  resources retains their LDAP objects because `Delete` is excluded.
- `attributes.yaml`: attribute documents referenced by those entries.
- The unchanged encrypted bootstrap credential Secret.

The entries are nine OUs, two password policies, `uid=admin`, `uid=auth`, and the
administrator group. Authorization, consent and token records remain runtime data.
Canaille binds using the root DN; a narrower service identity is tracked in
[#119](https://github.com/soupglasses/ops/issues/119).

Reconciliation owns declared schema and password-policy attributes. Passwords,
human names, email addresses and administrator membership are create-only defaults.
Existing passwords, JPEG photos, profiles and members survive reconciliation. Administrative membership changes belong in Canaille.

Flux substitutes the existing `ldap-admin-credentials` bootstrap hash keys into
the new attribute Secret inside the cluster. A targeted patch appends that Secret
after the global substitution-source patch; it preserves `cluster-settings` and
`cluster-secrets`. These are single-line RFC2307 hashes, not arbitrary JSON input. Missing bootstrap inputs
must be detected before enabling creation; `optional: false` checks the Secret's
existence, not individual keys.

Application namespaces continue using the guarded
`ClusterProviderConfig/directory`, with namespace opt-in, allowed parent DNs and
namespace-prefixed RDNs. Grafana uses the existing `OAuth2Client` composition in
`monitoring`, its own encrypted client credential, PKCE and signed ID-token
validation. Only `monitoring.grafana-admins` can sign in through OIDC; the existing
local recovery administrator remains available. See
[Grafana sign-in](../kubernetes/apps/monitoring/victoria-metrics/identity/README.md).

## Recovery

Restore OpenLDAP through the existing VolSync destination and PVC `dataSourceRef`
contract before applying the provider and directory entries. The restored DNs are
adopted again from Git; no Terraform state import is needed. Create-only defaults
are used only if an entry is absent. Never rebuild an empty directory over the
only surviving data copy.

Recovery requires the repository, the existing SOPS age key, off-cluster backup
credentials and endpoint, and the pinned application/provider images or their
recorded rebuild paths. These credentials are not recorded here. Follow
[OpenLDAP recovery](openldap-nfrastack-migration.md#recovery) and the
[VolSync contract](../kubernetes/components/volsync/README.md) for ordering,
retention and selecting an older known-good recovery point.
