<!--
SPDX-FileCopyrightText: 2025 Sofie <sofie+git@mailbox.org>

SPDX-License-Identifier: MIT
-->

# Network topology

A MikroTik RB5009 routes the home network. The cluster's services sit on Cilium
LoadBalancer addresses that Cilium advertises to the router over BGP, with `nas` as the
next hop. The router configuration itself is in
[RouterOS operations](routeros-bgp-config.md).

```mermaid
flowchart TB
  internet((Internet))
  router["RB5009<br/>WireGuard on UDP 51821"]
  lan["Trusted LAN"]
  vpn["WireGuard clients"]
  subgraph servers["Server VLAN 71"]
    nas["nas"]
    public["Public VIP"]
    private["Private VIP"]
  end

  internet -- "IPv4: DNAT from the WAN address<br/>IPv6: routed" --> router
  router -- "BGP, next hop nas" --> public
  router -- "BGP, next hop nas" --> private
  lan -- "any" --> nas
  vpn -- "any" --> nas
  lan -- "HTTPS" --> private
  vpn -- "HTTPS" --> private
  nas -- "printer and Home Assistant only" --> lan
  servers -- "egress" --> internet
```

| Network | IPv4 | IPv6 |
| --- | --- | --- |
| WAN, `ether1` | `80.248.139.51/24`, DHCP reservation from the ISP | `2a13:e740:285:893a::2/64`, static, gateway `::1` |
| Routed allocation | | `2a13:e745:1ee8::/48` |
| Trusted LAN, `bridge` | `172.21.69.0/24`, router `.1` | `2a13:e745:1ee8:69::/64`, SLAAC, router `::1` |
| WireGuard, UDP `51821` | `172.21.70.0/24` | `2a13:e745:1ee8:70::/64`, reserved |
| Server VLAN 71, `ether8` | `172.21.71.0/24`, router `.1` | `2a13:e745:1ee8:71::/64`, router `::1` |
| `nas` | `172.21.71.10` | `2a13:e745:1ee8:71::10` |
| Public VIP | `172.21.68.10/32` | `2a13:e745:1ee8:68::10/128` |
| Private VIP | `172.21.68.11/32` | |

The router is AS `64513` and Cilium is AS `64512`. Each local network's IPv6 subnet ID
matches its IPv4 network or VLAN number.

## Rules the diagram doesn't show

- The server VLAN can't open connections to the trusted LAN. The two exceptions are TCP
  from `nas` to the 3D printer, and TCP 8123 from `nas` to Home Assistant. Replies to
  connections the LAN opened are allowed.
- WAN UDP `51821` stays on the router for WireGuard. All other WAN TCP and UDP to the
  public IPv4 address goes to the public VIP, so Kubernetes decides which ports are open.
- Over IPv6, the router only forwards the public services' ports to the public VIP. When
  you publish a new port, add it to the router's IPv6 filter as well.
- LAN connections to `80.248.139.51` are translated to the public VIP and masqueraded.
- The private VIP accepts HTTPS from the trusted LAN, WireGuard and `nas`, and nothing
  else. It has no WAN mapping and no IPv6 address.
- The router accepts only the VIP routes from Cilium. Pod networks aren't advertised.
- DHCP and router advertisements hand out the router as DNS resolver, and it forwards
  queries over DNS over HTTPS. Clients that pick another resolver can still reach it; a
  firewall counter records those direct UDP/53 flows without blocking them.

## See also

- [RouterOS operations](routeros-bgp-config.md), the router configuration and its recovery
- [Public Gateway](../kubernetes/apps/network/public-gateway/README.md), the public
  services and their ports
- [Private Gateway](../kubernetes/apps/network/private-gateway/README.md), the
  LAN-only services
