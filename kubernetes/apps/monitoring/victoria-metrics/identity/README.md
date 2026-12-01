<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>
SPDX-License-Identifier: MIT
-->

# Grafana sign-in

Grafana signs in through Canaille with the `monitoring.grafana` client. Only members of
`monitoring.grafana.admin` may use it, and they become Grafana server administrators;
manage membership in Canaille. The local recovery administrator in `grafana-auth` keeps
working without OIDC, and there is no automatic redirect.

The image is [a Grafana fork](https://github.com/soupglasses/grafana/releases/tag/v13.2.4-oidc.1)
with one commit that syncs Canaille's `picture` claim to the profile. Its release holds
the source, patch and Dockerfile for a rebuild. To roll back, remove the image override;
users only need to sign in again.

`scripts/test_grafana_oidc.py` runs these authentication settings against a real
Grafana container and a synthetic provider; it needs Docker.
