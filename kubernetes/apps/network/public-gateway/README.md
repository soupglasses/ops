<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: 0BSD
-->

# Public Gateway

Everything public shares one service address: `172.21.68.10` and `2a13:e745:1ee8:68::10`.
Public IPv4 DNS points at the router's WAN address, which forwards to it. Public IPv6 DNS
points straight at it. HTTPS goes through [Envoy Gateway](../envoy-gateway/README.md), and
other protocols use Cilium LoadBalancer Services on the same address.

| Endpoint | Backend | Exposure |
| --- | --- | --- |
| `auth.finnes.dev` HTTPS | `identity/canaille:80` | Public Gateway |
| `grafana.finnes.dev` HTTPS | `monitoring/victoria-metrics-grafana:80` | Public Gateway |
| `mc.finnes.dev:25565` TCP | `default/minecraft:25565` | Cilium LoadBalancer |
| `mc.finnes.dev:24454` UDP | Minecraft voice chat | Same LoadBalancer |
| `openldap.identity.svc:636` TLS | OpenLDAP | Private ClusterIP |
| `minecraft-rcon.default.svc:25575` TCP | Minecraft RCON | Private ClusterIP |

Routes from `identity` and `monitoring` can attach. HTTP only redirects to HTTPS for the
hostnames listed in `app/httproute.yaml`. To add an endpoint, follow
[Adding an endpoint](../envoy-gateway/README.md#adding-an-endpoint). The Gateway's target
annotation keeps ExternalDNS pointing public names at these public addresses.

## Management access

SSH and the Kubernetes API only answer on the management addresses, `172.21.71.10` and
`2a13:e745:1ee8:71::10`, never on the service address. After network maintenance, run:

```sh
task ansible:firewall:verify
```

> [!CAUTION]
> Keep the host firewall enforcing during recovery. To undo a bad firewall change, use the
> [saved-policy rollback](../../../../docs/rke2-operations.md#host-firewall). Don't delete
> the host policy to get back in.

## Verification

After a recovery or a controller upgrade, check over both IPv4 and IPv6:

1. TLS, the HTTP redirect, the login pages and OIDC discovery.
2. Minecraft, voice chat included.
3. Route `Accepted` and `ResolvedRefs` conditions, plus the EnvoyProxy and
   ClientTrafficPolicy status. Check these even when the Gateway is `Programmed`.
4. That unrelated pods can't reach backend ports, and unpublished ports on the service
   address are closed. For UDP, a timeout doesn't show that a port is closed, so look for
   Cilium drop verdicts.

## References

- [Envoy Gateway Kubernetes service settings](https://gateway.envoyproxy.io/docs/api/extension_types/#kubernetesservicespec)
