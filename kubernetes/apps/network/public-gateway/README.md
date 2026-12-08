<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: 0BSD
-->

# Public Gateway

The public endpoints share one service address, `172.21.68.10` and
`2a13:e745:1ee8:68::10`. Public IPv4 DNS points at the router's WAN address, which
forwards to it; public IPv6 DNS points at it directly. HTTPS goes through
[Envoy Gateway](../envoy-gateway/README.md), and other protocols use Cilium LoadBalancer
Services on the same address.

| Endpoint | Backend | Exposure |
| --- | --- | --- |
| `auth.finnes.dev` HTTPS | `identity/canaille:80` | Public Gateway |
| `grafana.finnes.dev` HTTPS | `monitoring/victoria-metrics-grafana:80` | Public Gateway |
| `mc.finnes.dev:25565` TCP | `default/minecraft:25565` | Cilium LoadBalancer |
| `mc.finnes.dev:24454` UDP | Minecraft voice chat | Same LoadBalancer |
| `openldap.identity.svc:636` TLS | OpenLDAP | Private ClusterIP |
| `minecraft-rcon.default.svc:25575` TCP | Minecraft RCON | Private ClusterIP |

Routes from `identity` and `monitoring` may attach. HTTP redirects to HTTPS for the
hostnames listed in `app/httproute.yaml`. Add an
endpoint as described in [Envoy Gateway](../envoy-gateway/README.md#adding-an-endpoint).
The Gateway's target annotation keeps ExternalDNS pointing public names at the public
addresses.

## Management access

SSH and the Kubernetes API are reachable only on the management addresses `172.21.71.10`
and `2a13:e745:1ee8:71::10`, never on the service address. Run
`task ansible:firewall:verify` after network maintenance.

> [!CAUTION]
> Keep the host firewall enforcing during recovery. Roll a bad firewall change back with
> the [saved-policy procedure](../../../../docs/rke2-operations.md#host-firewall), not by
> deleting the host policy.

## Verification

After recovery or a controller upgrade, check over both IPv4 and IPv6:

- TLS, the HTTP redirect, the login pages and OIDC discovery;
- Minecraft, including voice chat;
- route `Accepted` and `ResolvedRefs` conditions and the EnvoyProxy and
  ClientTrafficPolicy status, not only Gateway `Programmed`;
- that unrelated pods cannot reach backend ports and unpublished ports on the service
  address are closed. For UDP, look for Cilium drop verdicts rather than a timeout.

## References

- [Envoy Gateway Kubernetes service settings](https://gateway.envoyproxy.io/docs/api/extension_types/#kubernetesservicespec)
