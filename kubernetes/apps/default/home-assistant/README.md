<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: MIT
-->

# Home Assistant

Home Assistant runs on its own host on the trusted LAN, outside the cluster. The cluster
only publishes it at `https://ha.home.finnes.dev` through the
[private Gateway](../../network/private-gateway/README.md), using a selectorless Service
whose EndpointSlice points at the host's static lease.

> [!IMPORTANT]
> The host's address appears in both the EndpointSlice and the
> [router rule](../../../../docs/routeros-bgp-config.md#home-assistant-access). Change
> them together.

## Setup

In Home Assistant, under **Settings > System > Network**, enable `X-Forwarded-For` and
add the NAS, `172.21.71.10`, as a trusted proxy. Requests from the Gateway arrive from
that address. An `http:` block in `configuration.yaml` has no effect once these settings
are managed in the UI.

Set the companion app's server URL to `https://ha.home.finnes.dev`.
