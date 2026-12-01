<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: MIT
-->

# PancakeSlicer

[PancakeSlicer](https://github.com/ZimengXiong/PancakeSlicer) slices models in the
browser and sends prints to the Bambu Lab A1 mini. It is served at
`https://pancake.home.finnes.dev` through the
[private Gateway](../../network/cilium-private-gateway/README.md), so only the trusted
LAN and VPN can reach it.

## Sign-in

PancakeSlicer has no user accounts and serves every read request, including the camera
stream, without authentication. It therefore listens on loopback only, and the sidecar
from the [oauth2-proxy component](../../../components/oauth2-proxy/README.md) is the
pod's single entry point. The proxy signs users in through
Canaille with the `default.pancakeslicer` client. Canaille admits only members of
`default.pancakeslicer.user`; manage that membership in Canaille. The health endpoint
is the one path the proxy serves without a session, for the kubelet probes.

## Printer

The printer must be in LAN Only mode with Developer Mode enabled, or it refuses print
and control commands. Add it in the PancakeSlicer interface with host
`bambulab-a1-mini.home.arpa`, its serial number and its access code. Discovery cannot
find it from the pod network. PancakeSlicer stores the access code on its data volume;
it is not kept in Git.

The pod reaches the printer by that DNS name only. The name, the egress policy and the
[router rule](../../../../docs/routeros-bgp-config.md#printer-access) all follow the
printer's static DHCP lease.

## Data

The data volume holds projects, profiles and the printer connection. It is
deliberately not backed up: after a rebuild, add the printer again and re-import any
profiles.
