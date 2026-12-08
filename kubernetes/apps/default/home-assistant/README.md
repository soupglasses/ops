<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: MIT
-->

# Home Assistant

Home Assistant runs on its own machine on the LAN, not in the cluster. The cluster only
puts it behind the [private Gateway](../../network/private-gateway/README.md) at
`https://ha.home.finnes.dev`, through a Service with a hand-written EndpointSlice that
points at the host's static lease.

> [!IMPORTANT]
> The host's address lives in two places: the EndpointSlice and the
> [router rule](../../../../docs/routeros-bgp-config.md#home-assistant-access). Change both
> at once.

## Setup

Home Assistant rejects proxied requests until it trusts the proxy:

1. Open **Settings > System > Network**.
2. Enable `X-Forwarded-For`.
3. Add the NAS, `172.21.71.10`, as a trusted proxy. The Gateway's requests arrive from
   that address.

Leave out the `http:` block in `configuration.yaml`. Home Assistant ignores it once these
settings are managed in the UI.

In the companion app, set the server URL to `https://ha.home.finnes.dev`.
