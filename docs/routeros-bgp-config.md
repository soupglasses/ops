<!--
SPDX-FileCopyrightText: 2025 Sofie <sofie+git@mailbox.org>

SPDX-License-Identifier: MIT
-->

# RouterOS server VLAN and Cilium BGP configuration

This records the desired RB5009 configuration for native public ingress. It omits
unrelated default, LAN, container, and remote-access WireGuard configuration.
Private keys are never included.

## Native IPv6

The ISP routes `2a13:e745:1ee8::/48` to the static WAN address. Each local network
gets a `/64` whose subnet ID follows the corresponding IPv4 network or VLAN number.
The WireGuard range remains reserved. Kubernetes uses
`2a13:e745:1ee8:68::10/128` as its shared public service VIP.

```routeros
/ipv6/address
add address=2a13:e740:285:893a::2/64 interface=ether1 advertise=no \
    comment="ISP static IPv6 WAN"
add address=2a13:e745:1ee8:69::1/64 interface=bridge advertise=yes \
    comment="Trusted LAN IPv6"
add address=2a13:e745:1ee8:71::1/64 interface=vlan71-servers advertise=yes \
    comment="Server VLAN 71 IPv6"

/ipv6/route
add dst-address=::/0 gateway=2a13:e740:285:893a::1%ether1 distance=1 \
    comment="ISP static IPv6 default"

/ipv6/nd
set 0 interface=bridge advertise-dns=self
add interface=vlan71-servers advertise-dns=self
```

Router advertisements run only on the trusted bridge and server VLAN, never the WAN.
RDNSS points clients at the RouterOS DNS resolver. The active reservations are:

```text
2a13:e745:1ee8:68::10/128  Kubernetes public service VIP
2a13:e745:1ee8:70::/64  remote-access WireGuard
```

The server VLAN is not a member of the broad `LAN` interface list. Add narrow rules
before the default non-LAN drops so it can use RouterOS DNS and reach the Internet
without gaining access to the trusted LAN. The isolation drop precedes the default
broad ICMPv6 forward accept.

```routeros
/ipv6/firewall/filter
add chain=input action=accept protocol=udp dst-port=53 \
    in-interface=vlan71-servers \
    place-before=[find where chain=input in-interface-list=!LAN action=drop] \
    comment="Allow IPv6 DNS UDP from server VLAN"
add chain=input action=accept protocol=tcp dst-port=53 \
    in-interface=vlan71-servers \
    place-before=[find where chain=input in-interface-list=!LAN action=drop] \
    comment="Allow IPv6 DNS TCP from server VLAN"
add chain=forward action=accept connection-state=new \
    in-interface=vlan71-servers out-interface-list=WAN \
    place-before=[find where chain=forward in-interface-list=!LAN action=drop] \
    comment="Allow server VLAN IPv6 internet egress"
add chain=forward action=drop connection-state=new \
    in-interface=vlan71-servers out-interface=bridge \
    place-before=[find where chain=forward protocol=icmpv6 action=accept] \
    comment="Block server VLAN IPv6 to trusted LAN"
```

## DNS observability

RouterOS is distributed as the resolver through IPv4 DHCP and IPv6 RDNSS, but client
DNS is not destination-NATed. A passthrough rule after FastTrack counts new direct
IPv4 UDP/53 flows without accepting, dropping, or redirecting them. Router-local DNS
does not traverse the forward chain and is therefore excluded.

```routeros
/ip/firewall/filter
add chain=forward action=passthrough connection-state=new protocol=udp \
    dst-port=53 dst-address-type=!local in-interface-list=!WAN \
    out-interface-list=WAN \
    place-before=[find where comment="defconf: accept established,related, untracked"] \
    comment="Count direct outbound DNS UDP"
```

## Server VLAN 71

The dedicated bridge avoids changing VLAN filtering on the trusted-LAN bridge.
`ether8` is an untagged access port; the bridge CPU is tagged so the VLAN interface
can provide routing and DHCP.

```routeros
/interface/bridge
add name=bridge-servers protocol-mode=rstp vlan-filtering=yes \
    comment="Server VLAN bridge"

/interface/vlan
add name=vlan71-servers interface=bridge-servers vlan-id=71 \
    comment="Server VLAN 71 L3 interface"

/interface/bridge/port
add bridge=bridge-servers interface=ether8 pvid=71 ingress-filtering=yes \
    frame-types=admit-only-untagged-and-priority-tagged \
    comment="Server VLAN 71 access port"

/interface/bridge/vlan
add bridge=bridge-servers vlan-ids=71 tagged=bridge-servers untagged=ether8 \
    comment="Server VLAN 71"

/ip/address
add address=172.21.71.1/24 interface=vlan71-servers \
    comment="Server VLAN gateway"
```

## DHCP

```routeros
/ip/pool
add name=dhcp-servers ranges=172.21.71.100-172.21.71.254

/ip/dhcp-server/network
add address=172.21.71.0/24 gateway=172.21.71.1 dns-server=172.21.71.1 \
    ntp-server=172.21.71.1 domain=home.arpa

/ip/dhcp-server
add name=dhcp-servers interface=vlan71-servers address-pool=dhcp-servers \
    lease-time=6h30m add-dns-entries-suffix=lan use-reconfigure=yes

/ip/dhcp-server/lease
add address=172.21.71.10 mac-address=30:9C:23:82:38:72 \
    server=dhcp-servers comment="nas"
```

The live DHCP server also runs the `dhcp-to-dns` lease script, whose source is
[`scripts/router-dhcp-to-dns.rsc`](../scripts/router-dhcp-to-dns.rsc). It maintains
`nas.home.arpa`, and `k8s.home.arpa` remains a CNAME to that name.

A static lease is the one place that ties a device's MAC address, IP address and name
together. The script names a lease by the hostname the device sends, or by the lease
comment when it sends none. Firewall rules and cluster workloads refer to the resulting
DNS name, so changing a device's address means changing its lease and nothing else.

```routeros
/ip/dhcp-server/lease
add address=172.21.69.50 mac-address=94:A9:90:22:6A:48 \
    server=dhcp comment="bambulab-a1-mini"
```

## BGP

```routeros
/routing/filter/rule
add chain=cilium-bgp-in-v4 \
    rule="if (dst in 172.21.68.10/32) {accept}" \
    comment="Accept Cilium LoadBalancer IP"
add chain=cilium-bgp-in-v4 rule="reject" comment="Reject other Cilium IPv4 routes"
add chain=cilium-bgp-in-v6 \
    rule="if (dst in 2a13:e745:1ee8:68::10/128) {accept}" \
    comment="Accept Cilium IPv6 LoadBalancer IP"
add chain=cilium-bgp-in-v6 rule="reject" comment="Reject other Cilium IPv6 routes"

/routing/bgp/connection
add name=cilium-bgp instance=bgp-instance-1 remote.address=172.21.71.10 remote.as=64512 \
    local.address=172.21.71.1 local.role=ebgp connect=no listen=yes \
    multihop=no input.filter=cilium-bgp-in-v4 \
    comment="Cilium BGP peering - home cluster"
add name=cilium-bgp-v6 instance=bgp-instance-1 remote.address=2a13:e745:1ee8:71::10 remote.as=64512 \
    local.address=2a13:e745:1ee8:71::1 local.role=ebgp connect=no listen=yes \
    multihop=no input.filter=cilium-bgp-in-v6 \
    comment="Cilium IPv6 BGP peering - home cluster"
```

Cilium advertises `172.21.68.10/32` and `2a13:e745:1ee8:68::10/128` with their matching
node-address next hops. RouterOS does not need either pod CIDR for ingress forwarding,
so the filters deliberately reject every other route.

Both sessions require distinct TCP-MD5 passwords matching the existing encrypted
Ansible inventory and the `password` keys in `cilium-bgp-ipv4-auth` and
`cilium-bgp-ipv6-auth` in `kube-system`. An operator supplies those values through the
router administrator interface; they are intentionally absent from these examples.
Preserve configured passwords when adopting the router into native management.

## Firewall policy

These input accepts must be before `defconf: drop all not coming from LAN`. The
forward drop must be after established/related acceptance and before later forwarding
accepts.

```routeros
/ip/firewall/filter
add chain=input action=accept in-interface=vlan71-servers protocol=udp \
    dst-port=67 comment="Allow DHCP from server VLAN"
add chain=input action=accept in-interface=vlan71-servers protocol=udp \
    dst-port=53,123 comment="Allow DNS and NTP from server VLAN"
add chain=input action=accept in-interface=vlan71-servers protocol=tcp \
    dst-port=53 comment="Allow DNS from server VLAN"
add chain=input action=accept in-interface=vlan71-servers \
    src-address=172.21.71.10 dst-address=172.21.71.1 protocol=tcp \
    dst-port=179 comment="Allow BGP from Cilium on server VLAN"

add chain=forward action=drop connection-state=new \
    src-address=172.21.71.0/24 dst-address=172.21.69.0/24 \
    comment="Block server VLAN initiating to trusted LAN"

/ipv6/firewall/filter
add chain=input action=accept in-interface=vlan71-servers \
    src-address=2a13:e745:1ee8:71::10 dst-address=2a13:e745:1ee8:71::1 \
    protocol=tcp dst-port=179 comment="Allow IPv6 BGP from Cilium"
```

The established/related rule allows replies when a trusted-LAN client initiated the
connection. There is intentionally no server-VLAN-to-WAN drop.

## Native public ingress

The UDP exception keeps the direct remote-access WireGuard listener on RouterOS.
Kubernetes services determine which of the translated ports have listeners.

```routeros
/ip/firewall/nat
add chain=dstnat action=dst-nat in-interface=ether1 \
    dst-address=80.248.139.51 protocol=tcp to-addresses=172.21.68.10 \
    comment="Native WAN TCP to Cilium LoadBalancer"
add chain=dstnat action=dst-nat in-interface=ether1 \
    dst-address=80.248.139.51 protocol=udp dst-port=!51821 \
    to-addresses=172.21.68.10 \
    comment="Native WAN UDP to Cilium LoadBalancer except WireGuard"
add chain=dstnat action=dst-nat in-interface-list=LAN \
    dst-address=80.248.139.51 protocol=tcp to-addresses=172.21.68.10 \
    comment="Hairpin native WAN TCP to Cilium LoadBalancer"
add chain=dstnat action=dst-nat in-interface-list=LAN \
    dst-address=80.248.139.51 protocol=udp dst-port=!51821 \
    to-addresses=172.21.68.10 \
    comment="Hairpin native WAN UDP to Cilium LoadBalancer except WireGuard"
add chain=srcnat action=masquerade src-address-list=LAN \
    dst-address=172.21.68.10 comment="Hairpin native WAN ingress masquerade"

/ip/firewall/filter
add chain=input action=accept in-interface=ether1 dst-address=80.248.139.51 \
    protocol=udp dst-port=51821 \
    comment="Allow wireguard-local on native WAN"
add chain=forward action=accept connection-nat-state=dstnat \
    dst-address=172.21.68.10 \
    comment="Allow dstnat flows to Cilium LoadBalancer IP"

/ipv6/firewall/filter
add chain=forward action=accept in-interface=ether1 \
    dst-address=2a13:e745:1ee8:68::10 protocol=tcp dst-port=80,443,25565 \
    comment="Allow public IPv6 TCP services to Cilium"
add chain=forward action=accept in-interface=ether1 \
    dst-address=2a13:e745:1ee8:68::10 protocol=udp dst-port=24454 \
    comment="Allow public IPv6 UDP services to Cilium"
```

## Changes and recovery

The `add` blocks above describe a clean installation; on the existing router, update
the named objects in place and keep rule order. Before a change, save a
password-encrypted binary backup off the router and use
[Safe Mode](https://help.mikrotik.com/docs/spaces/ROS/pages/328155/Configuration+Management).
On the same device, restore that backup. On replacement hardware, apply this recipe
with the independently held secrets in this order: management and WireGuard,
VLAN/DNS/NTP, firewall/NAT, BGP, then public traffic.

To rotate a BGP password, change one family at a time: update the encrypted inventory
and the RouterOS connection's TCP-MD5 password, run `task ansible:apply` to update the
Cilium Secret, and check the session and VIP route before the other family.

## Ops scripts

The scripts in `scripts/router-*.rsc` add named rules only when absent, placed
before the existing anchor rules, and check those anchors first:

| Script | Adds |
| --- | --- |
| `router-private-gateway.rsc` | BGP import of the private VIP and TCP 443 from the LAN, VPN and NAS, then a drop for other traffic to it |
| `router-pancakeslicer.rsc` | NAS to printer TCP (the printer picks a new FTPS data port per upload), and installs `router-dhcp-to-dns.rsc` |
| `router-home-assistant.rsc` | NAS to Home Assistant TCP 8123 |

The address lists hold the DNS names `dhcp-to-dns` derives from static leases.
Take an encrypted off-device backup, open a separate `ssh router` session in Safe
Mode, then upload and import the script. Use `/import`, not individual CLI lines, so
conditional blocks parse together:

```sh
scp -O scripts/router-dhcp-to-dns.rsc router:ops-dhcp-to-dns.rsc
scp -O scripts/router-private-gateway.rsc router:ops-private-gateway.rsc
ssh router '/import file-name=ops-private-gateway.rsc'
```

Check rule order and public service reachability before releasing Safe Mode. Each
script's rules carry an `ops:<name>:` comment prefix, so one script's additions can be
removed on their own:

```routeros
/ip/firewall/filter/remove [find where comment~"^ops:cilium:private:"]
/routing/filter/rule/remove [find where comment~"^ops:cilium:private:"]
/ip/firewall/address-list/remove [find where comment~"^ops:pancakeslicer:"]
```
