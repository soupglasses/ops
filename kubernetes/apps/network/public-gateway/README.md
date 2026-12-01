<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: 0BSD
-->

# Public gateway

[Envoy Gateway](../envoy-gateway/README.md) handles HTTP/TLS routing through
Gateway API. Cilium handles TCP/UDP load balancing through Kubernetes Services.

| Endpoint | Backend | Exposure |
| --- | --- | --- |
| `auth.finnes.dev` HTTPS | `identity/canaille:80` | Public Gateway |
| `grafana.finnes.dev` HTTPS | `monitoring/victoria-metrics-grafana:80` | Public Gateway |
| `mc.finnes.dev:25565` TCP | `default/minecraft:25565` | Cilium LoadBalancer |
| `mc.finnes.dev:24454` UDP | Minecraft voice chat | Same LoadBalancer |
| `openldap.identity.svc:636` TLS | OpenLDAP | Private ClusterIP |
| `minecraft-rcon.default.svc:25575` TCP | Minecraft RCON | Private ClusterIP |

The shared VIP is `172.21.68.10` and `2a13:e745:1ee8:68::10`. Public IPv4 DNS
points at the router's WAN address, which forwards traffic to the VIP. Public IPv6
DNS points directly at the VIP. Sharing Services use `Cluster` traffic policy.
The Gateway exposes ports 80/443 without NodePorts or host networking. Minecraft
uses native Services.

## Routing and policy

`app/gateway.yaml` defines the listeners and the VIP, and `app/envoyproxy.yaml`
makes the proxy dual-stack. `app/httproute.yaml` redirects HTTP to HTTPS and
attaches backend routes from the identity and monitoring namespaces. TLS uses the
existing DNS01 ClusterIssuer. Authentication remains in each application, with
WebSocket upgrades supported by Envoy.

ExternalDNS watches Services and HTTPRoutes. The Gateway target annotation keeps
public DNS pointed at the public addresses, rather than the private IPv4 VIP.
Preserve its TXT ownership settings when changing routes or controllers.

Frontend policies admit the Gateway proxies, host probes and monitoring. See
[Envoy Gateway policy](../envoy-gateway/README.md#policy) for the proxy's own
egress and what adding an endpoint requires.

The host policy preserves SSH and Kubernetes API access on management addresses
`172.21.71.10` and `2a13:e745:1ee8:71::10`. Neither port is published on the service
VIP. Run `task ansible:firewall:verify` after network maintenance to check fresh
connections over both families, BGP peers and policy enforcement.

## Recovery

Flux recreates the Gateway after [Envoy Gateway](../envoy-gateway/README.md), and
cert-manager reissues the certificate using the independently recoverable DNS
credentials. The proxy holds no application data.

After recovery or a controller upgrade, verify both address families: TLS and
HTTP redirects, application health and login pages, OIDC discovery, access logs,
Minecraft, and fresh management connections. Check route Accepted/ResolvedRefs
conditions and the EnvoyProxy and ClientTrafficPolicy status as well as Gateway
Programmed.
Prove unrelated pods cannot reach backend ports directly and unpublished VIP
ports are closed. For UDP, inspect Cilium drop verdicts rather than relying on a
timeout alone.

Revert faulty routing changes through Git. Keep the host firewall enforcing during
recovery and use the [saved-policy rollback procedure](../../../../docs/rke2-operations.md#host-firewall-handoff)
for a firewall change. Do not delete the host policy to restore connectivity.

## References

- [Envoy Gateway Kubernetes service settings](https://gateway.envoyproxy.io/docs/api/extension_types/#kubernetesservicespec)
