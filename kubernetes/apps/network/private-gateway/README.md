<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: MIT
-->

# Private Gateway

The private Gateway serves HTTPS on `172.21.68.11`, an IPv4-only address that is not
reachable from the internet. Cilium advertises it to RouterOS over BGP next to the public
address, `172.21.68.10`. Only the trusted LAN `172.21.69.0/24`, the VPN `172.21.70.0/24`
and the NAS `172.21.71.10/32` may connect to TCP 443, both in the router firewall and in
the Gateway Service's source ranges.

Routes from `media` and `default` may attach, such as Jellyfin and PancakeSlicer. Add an
endpoint as described in [Envoy Gateway](../envoy-gateway/README.md#adding-an-endpoint).

ExternalDNS publishes each hostname as a DNS-only A record with the private address, taken
from the Gateway's status. There is no AAAA record.

> [!WARNING]
> Keep Cloudflare proxying disabled for these hostnames, and never copy the public
> Gateway's WAN target annotation onto a private route.

## Router

The router must accept the exact `/32` prefix from Cilium and restrict TCP 443 to the
trusted sources, with no WAN NAT mapping to the private address. Configure this before
the Gateway's Service exists, and keep it recoverable without the cluster; see [RouterOS operations](../../../../docs/routeros-bgp-config.md).

## Verification

Run the checks after Cilium or router maintenance:

```sh
task ansible:gateway:test
task ansible:gateway:verify
```

The live check runs from the NAS and covers the Service, BGP advertisement, route
attachment, TLS and Jellyfin health, and that neither public address serves Jellyfin. It
cannot prove that outside sources are denied. Check that by hand: from an untrusted network,
TCP 443 on the private address must be refused, and the router's drop counters should
rise.

If reachability fails, compare the routes Cilium advertises with what RouterOS received,
its prefix filter and its firewall counters.

References: [Cilium BGP advertisements](https://docs.cilium.io/en/stable/network/bgp-control-plane/bgp-control-plane-configuration/#bgp-advertisements),
[Envoy Gateway Kubernetes service settings](https://gateway.envoyproxy.io/docs/api/extension_types/#kubernetesservicespec).
