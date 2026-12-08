<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: MIT
-->

# Private Gateway

The private Gateway serves HTTPS on `172.21.68.11`. It is IPv4 only and can't be reached
from the internet. Cilium advertises it to RouterOS over BGP, next to the public address
`172.21.68.10`.

Only these sources may connect to TCP 443. Both the router firewall and the Gateway
Service's source ranges enforce the list:

- the trusted LAN, `172.21.69.0/24`
- the VPN, `172.21.70.0/24`
- the NAS, `172.21.71.10/32`

Routes from `media` and `default` can attach, which covers Jellyfin and PancakeSlicer. To
add one, follow [Adding an endpoint](../envoy-gateway/README.md#adding-an-endpoint).

ExternalDNS publishes each hostname as a DNS-only A record pointing at the private address,
which it reads from the Gateway's status. There is no AAAA record.

> [!WARNING]
> Keep Cloudflare proxying off for these hostnames. Never copy the public Gateway's WAN
> target annotation onto a private route.

## Router

Set the router up before the Gateway's Service exists:

1. Accept the exact `/32` prefix from Cilium.
2. Allow TCP 443 to the private address from the trusted sources only.
3. Make sure no WAN NAT mapping points at the private address.

This configuration has to be recoverable without the cluster. See
[RouterOS operations](../../../../docs/routeros-bgp-config.md).

## Verification

After Cilium or router maintenance, run:

```sh
task ansible:gateway:test
task ansible:gateway:verify
```

The live check runs from the NAS. It covers the Service, the BGP advertisement, route
attachment, TLS and Jellyfin's health, and checks that neither public address serves
Jellyfin.

It can't tell you whether outside sources are blocked. Check that from an untrusted
network: TCP 443 on the private address must be refused, and the router's drop counters
should go up.

If the address is unreachable, compare what Cilium advertises with what RouterOS received,
then look at the router's prefix filter and firewall counters.

## References

- [Cilium BGP advertisements](https://docs.cilium.io/en/stable/network/bgp-control-plane/bgp-control-plane-configuration/#bgp-advertisements)
- [Envoy Gateway Kubernetes service settings](https://gateway.envoyproxy.io/docs/api/extension_types/#kubernetesservicespec)
