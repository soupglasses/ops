<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: MIT
-->

# Home Assistant

Home Assistant runs on its own host on the trusted LAN. The cluster only publishes it
through the [private Gateway](../../network/private-gateway/README.md), which terminates
TLS and forwards plain HTTP to the host. The EndpointSlice address and the
[router rule](../../../../docs/routeros-bgp-config.md#ops-scripts) follow the host's
static lease; change them together.

Home Assistant rejects forwarded requests from untrusted proxies. Under Settings >
System > Network, enable `X-Forwarded-For` and add the NAS address as a trusted proxy,
since Cilium masquerades the Gateway's requests to it. Settings made there override an
`http:` block in `configuration.yaml`.
