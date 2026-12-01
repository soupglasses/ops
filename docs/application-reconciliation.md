<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>
SPDX-License-Identifier: MIT
-->

# Application identity and settings

Flux owns application declarations and ordering. Crossplane reconciles identity and
application configuration through typed APIs: the native
[LDAP provider](https://github.com/soupglasses/provider-ldap) and the Upjet
[Jellyfin provider](https://github.com/soupglasses/provider-jellyfin). Ops owns the
identity XRDs and Compositions; the providers carry no application-specific schema.

## Identity

Human identities live in LDAP and are administered through Canaille. Applications use
SSO where supported and keep no separate human account list; a first-configuration or
recovery administrator is the exception.

Directory resources own only their declared attributes. Passwords, profiles and
memberships survive adoption and reconciliation. `deletionPolicy: Delete` removes the
LDAP object with its declaration; `Orphan` keeps it. Applications declare clients with
the `OAuth2Client` composition, as in
[Grafana's identity](../kubernetes/apps/monitoring/victoria-metrics/identity/README.md),
instead of embedding directory schema.

Jellyfin's groups start with only the non-login platform sentinel, and Canaille manages
human membership. Jellyfin accepts LDAP usernames and email aliases for the same
identity, so keep aliases unique.

OpenLDAP's access policy is
[its own file](../kubernetes/apps/identity/openldap/app/access-policy.ldif); a change
rolls the workload through the generated ConfigMap name.

## Recovery

Persistent applications restore missing data from S3 before starting, following the
[VolSync contract](../kubernetes/components/volsync/README.md). A restore drill must
check usable application contents.

Jellyfin is the exception: its configuration and media have no backups. On empty
storage Crossplane recreates the first administrator, LDAP settings and libraries;
preferences and playback history are lost.
