<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: MIT
-->

# Home Assistant

Home Assistant runs on its own host on the trusted LAN, outside the cluster. The
cluster only publishes it at `https://ha.home.finnes.dev` through the
[private Gateway](../../network/cilium-private-gateway/README.md). The Gateway
terminates TLS with its Let's Encrypt certificate, so clients need no private CA, and
forwards plain HTTP to Home Assistant on port 8123.

The selectorless Service and its EndpointSlice point at the host's static lease,
`172.21.69.9`. The Gateway's proxy egress policy allows that Service on port 8123, and
the [router rule](../../../../docs/routeros-bgp-config.md#home-assistant-access) lets the
NAS open connections to it. Change the address in the EndpointSlice and the router
script together.

## Home Assistant configuration

Home Assistant rejects forwarded requests from proxies it does not trust. Under
Settings > System > Network, enable `X-Forwarded-For` and add the NAS, `172.21.71.10`, as
a trusted proxy. Cilium masquerades the Gateway's requests to that address. Home
Assistant ignores an `http:` block in `configuration.yaml` once these settings are
managed in the UI.

Set the companion app's server URL to `https://ha.home.finnes.dev`.
