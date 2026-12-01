<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: MIT
-->

# Private HTTPS Gateway

The private Gateway serves applications that only the trusted LAN, the VPN and the NAS
may reach. Its VIP is advertised over the existing BGP sessions but has no WAN NAT
mapping; the router's exact-prefix filter and firewall rules, in the
[ops scripts](../../../../docs/routeros-bgp-config.md#ops-scripts), enforce who can
connect. The Service repeats the same source ranges. Configure the router before
allocating a new VIP.

ExternalDNS publishes a DNS-only A record with the private address, read from the
Gateway status, so routes need no target annotation and certificates still issue
through DNS01. Keep Cloudflare proxying off and never copy the public Gateway's WAN
target annotation.

To attach an application, add an HTTPRoute to the `https` listener from an allowed
namespace and allow its backend port in the
[proxy egress policy](../envoy-gateway/README.md#policy). If it does not answer,
compare Cilium's advertised routes with the route RouterOS received and its firewall
counters.
