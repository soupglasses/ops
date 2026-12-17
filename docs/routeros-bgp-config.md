<!--
SPDX-FileCopyrightText: 2025 Sofie <sofie+git@mailbox.org>

SPDX-License-Identifier: MIT
-->

# RouterOS operations

The RB5009 is configured by hand through WinBox or the RouterOS CLI. This page is the
recipe for the parts the cluster depends on: the server VLAN, IPv6, BGP with Cilium, the
firewall and public ingress. Together with the scripts in `scripts/`, it is what you
rebuild the router from. It leaves out the default, LAN, container and WireGuard
configuration, and never includes private keys. For the address plan and the traffic
paths, see [network topology](network-topology.md).

- [Making changes](#making-changes)
- [Server VLAN 71](#server-vlan-71)
- [DHCP](#dhcp)
- [Local DNS](#local-dns)
- [IPv6](#ipv6)
- [BGP](#bgp)
- [Firewall](#firewall)
- [Public ingress](#public-ingress)
- [Scripted additions](#scripted-additions)
  - [Private application gateway](#private-application-gateway)
  - [Printer access](#printer-access)
  - [Home Assistant access](#home-assistant-access)
- [Verification](#verification)
- [BGP passwords](#bgp-passwords)
- [Recovery](#recovery)

## Making changes

> [!WARNING]
> The `add` commands below describe a clean installation. On a running router, find the
> named objects and change them in place. Pasting the recipe over an existing setup
> duplicates rules and breaks their order.

1. Save a password-encrypted binary backup and copy it off the router. Keep a sanitized
   text export and the RouterOS version with it.
2. Turn on Safe Mode for the session.
3. Make the change, keeping rule order, the exact prefix filters and WireGuard access
   intact.
4. Open a new administrator connection to confirm you can still get in, then release
   Safe Mode.

A text export leaves out secrets. Keep the BGP passwords, WireGuard keys, SSH keys and
backup passwords somewhere independent of the router. Never reset the whole router to
apply a Kubernetes change.

## Server VLAN 71

The servers get their own bridge, so VLAN filtering never changes on the trusted-LAN
bridge. `ether8` is an untagged access port, and the bridge CPU is tagged so the VLAN
interface can route and serve DHCP.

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

To build it without losing the link, create the bridge with `vlan-filtering=no`. Add the
VLAN interface, VLAN table, address, DHCP and firewall rules, move `ether8` over, and
only then turn filtering on.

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
add address=172.21.69.50 mac-address=94:A9:90:22:6A:48 \
    server=dhcp comment="bambulab-a1-mini"
```

`nas` sets its addresses statically. Its lease only keeps the address from being handed
to anything else.

The DHCP servers run the `dhcp-to-dns` lease script from
[`scripts/router-dhcp-to-dns.rsc`](../scripts/router-dhcp-to-dns.rsc). It names each
lease in `home.arpa` after the hostname the device sends, or after the lease comment when
it sends none. Firewall rules and workloads refer to these names, so to move a device,
change its static lease.

## Local DNS

```routeros
/ip/route
add dst-address=192.0.2.53/32 blackhole comment="Sink for home.arpa DNS"

/ip/dns/static
add name=home.arpa type=FWD forward-to=192.0.2.53 match-subdomain=yes \
    comment="Keep home.arpa local"
```

A static A record only answers A queries. RouterOS sends every other record type, and any
name it doesn't know, to the upstream DNS servers. The `FWD` entry keeps those `home.arpa`
queries on the router by forwarding them to a blackholed documentation address, so clients
get an empty answer.

Give local names A records. The `FWD` entry takes precedence over a CNAME, which leaves
the name without an address. An `NXDOMAIN` entry can't replace the `FWD` entry, because it
overrides the A records too.

To check it, query the router from a LAN client:

```bash
dig @172.21.69.1 nas.home.arpa A
dig @172.21.69.1 nas.home.arpa AAAA
```

The first returns `172.21.71.10`. The second returns `NOERROR` with no answer; `NXDOMAIN`
means the query went upstream.

## IPv6

The ISP routes the `/48` to the static WAN address. Router advertisements run on the
trusted bridge and the server VLAN only, and advertise the router as DNS server.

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

The server VLAN isn't in the `LAN` interface list. These rules go before the default
non-LAN drops so it can use the router's DNS and reach the internet. The isolation drop
goes before the default ICMPv6 forward accept.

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

## BGP

The filters accept only the exact VIP routes and reject everything else Cilium sends.

```routeros
/routing/filter/rule
add chain=cilium-bgp-in-v4 \
    rule="if (dst in 172.21.68.10/32) {accept}" \
    comment="Accept Cilium LoadBalancer IP"
add chain=cilium-bgp-in-v4 rule="reject" comment="ansible:cilium:bgp:v4:reject"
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

The private gateway script finds the IPv4 reject rule by its comment, so keep it. Both
connections also need their TCP-MD5 password; see [BGP passwords](#bgp-passwords).

## Firewall

The input accepts go before `defconf: drop all not coming from LAN`. The forward drop
goes after the established and related accept, and before any later forward accepts.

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

A passthrough rule after FastTrack counts new IPv4 DNS queries that go straight to an
outside resolver. It doesn't accept, drop or redirect them.

```routeros
/ip/firewall/filter
add chain=forward action=passthrough connection-state=new protocol=udp \
    dst-port=53 dst-address-type=!local in-interface-list=!WAN \
    out-interface-list=WAN \
    place-before=[find where comment="defconf: accept established,related, untracked"] \
    comment="Count direct outbound DNS UDP"
```

## Public ingress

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

When you publish a new port, add it to the IPv6 rules. The IPv4 rules already forward
every port except WireGuard's.

## Scripted additions

These scripts add rules only when they are missing, and stop unless the anchor rules
from the recipe above exist. To apply one:

1. Take an encrypted off-device backup.
2. Keep a separate interactive `ssh router` session open in Safe Mode.
3. Copy the script over and import it. Use `/import` so RouterOS parses each
   conditional block as a whole; don't paste the lines into the CLI one by one.

   ```bash
   scp -O scripts/router-<name>.rsc router:ops-<name>.rsc
   ssh router '/import file-name=ops-<name>.rsc'
   ```

4. Check the new rules and their order, public service reachability and a fresh
   administrator connection, then release Safe Mode.

### Private application gateway

[`router-private-gateway.rsc`](../scripts/router-private-gateway.rsc) accepts the
`172.21.68.11/32` route from Cilium, allows TCP 443 to it from the trusted LAN, WireGuard
and `nas` with both source prefix and incoming interface checked, and drops everything
else to that address. It adds no NAT. See the
[private Gateway](../kubernetes/apps/network/private-gateway/README.md).

To roll it back in Safe Mode:

```routeros
/ip/firewall/filter/remove [find where comment~"^ops:cilium:private:"]
/routing/filter/rule/remove [find where comment="ops:cilium:private:v4:accept"]
```

### Printer access

[`router-pancakeslicer.rsc`](../scripts/router-pancakeslicer.rsc) lets
[PancakeSlicer](../kubernetes/apps/default/pancakeslicer/README.md) on `nas` open TCP
connections to the 3D printer, on any port, since the printer picks a new FTPS data port
for every upload. The rule matches the address lists `nas` and `bambulab-a1-mini`, which
hold the names `dhcp-to-dns` gives the two static leases. The script also replaces a
hand-made printer DNS record with the one from the lease, so upload the current
`dhcp-to-dns` source first:

```bash
scp -O scripts/router-dhcp-to-dns.rsc router:ops-dhcp-to-dns.rsc
```

To roll it back in Safe Mode:

```routeros
/ip/firewall/filter/remove [find where comment="ops:pancakeslicer:printer"]
/ip/firewall/address-list/remove [find where comment~"^ops:pancakeslicer:"]
```

### Home Assistant access

[`router-home-assistant.rsc`](../scripts/router-home-assistant.rsc) lets the private
Gateway on `nas` reach
[Home Assistant](../kubernetes/apps/default/home-assistant/README.md) on TCP 8123. It needs
a static lease for Home Assistant at `172.21.69.9`.

To roll it back in Safe Mode:

```routeros
/ip/firewall/filter/remove [find where comment="ops:home-assistant:http"]
/ip/firewall/address-list/remove [find where comment~"^ops:home-assistant:"]
```

## Verification

```routeros
/routing/bgp/session/print detail
/ip/route/print detail where dst-address=172.21.68.10/32
/ipv6/route/print detail where dst-address=2a13:e745:1ee8:68::10/128
/ip/dhcp-server/lease/print detail where address=172.21.71.10
/interface/bridge/vlan/print detail where bridge=bridge-servers
/ipv6/firewall/filter/print stats
```

The VIP routes should point at `nas` on the server VLAN:

```text
172.21.68.10/32 gateway=172.21.71.10%vlan71-servers
2a13:e745:1ee8:68::10/128 gateway=2a13:e745:1ee8:71::10%vlan71-servers
```

From outside the home network, check HTTPS, Minecraft over TCP, voice chat over UDP, and
WireGuard on UDP 51821. Where a UDP service doesn't answer a probe, watch the NAT and
filter counters instead.

## BGP passwords

Each BGP connection has its own TCP-MD5 password. The same value is in the encrypted
Ansible inventory and in the `password` key of `cilium-bgp-ipv4-auth` or
`cilium-bgp-ipv6-auth` in `kube-system`. Set it on the router through the administrator
interface.

To rotate a password, do one address family per maintenance window:

1. Keep the previous inventory revision and a router backup.
2. Change the password in the encrypted inventory, and set the same value on the matching
   router connection.
3. Run `task ansible:apply` to update the Cilium Secret. The route drops briefly.
4. Check the session, the exact VIP route and outside traffic before you rotate the other
   family.

If peering doesn't come back, put the previous value back on both sides and check again.

> [!CAUTION]
> To revoke a password in an emergency, disable the BGP connection first and check that
> the route is withdrawn. Replace the password on both sides before you enable it again.
> Never remove authentication from a live session to get connectivity back.

## Recovery

`ansible/backups/router/` holds an encrypted binary backup, with its password encrypted
by SOPS next to it. Restoring it needs the age key and a compatible device and RouterOS
version. A binary backup doesn't move to different hardware.

1. On the same kind of device, restore the encrypted backup from the console or another
   independent management path.
2. On new hardware, rebuild from this recipe and the independently held secrets, adapting
   only the port mapping.

Restore in this order: management and WireGuard, then VLAN, DNS and NTP, then firewall and
NAT, then BGP, and public application traffic last. Check both address families and the
exact VIP routes with [the verification commands](#verification).

## References

- [Configuration management and Safe Mode](https://help.mikrotik.com/docs/spaces/ROS/pages/328155/Configuration+Management)
- [Backups](https://help.mikrotik.com/docs/spaces/ROS/pages/40992852/Backup)
