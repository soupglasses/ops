<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: 0BSD
-->

# Public gateway

The public Gateway serves HTTPS on the shared public VIP; Minecraft uses its own
Cilium LoadBalancer Services on the same VIP. Public IPv4 DNS points at the router's
WAN address, which forwards to the VIP, and IPv6 DNS points at the VIP directly.

The Gateway's target annotation keeps ExternalDNS pointing public names at those
public addresses instead of the private VIP. Preserve its TXT ownership settings when
changing routes or controllers.

Adding an endpoint needs its certificate hostname, HTTPRoute, frontend policy and
[proxy egress allowance](../envoy-gateway/README.md#policy) in the same change.
Applications handle their own authentication.

For a host firewall change, keep the policy enforcing and use the
[saved-policy rollback](../../../../docs/rke2-operations.md#host-firewall); never
delete the host policy to restore connectivity.
