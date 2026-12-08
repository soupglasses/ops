<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: MIT
-->

# PancakeSlicer

[PancakeSlicer](https://github.com/ZimengXiong/PancakeSlicer) slices models in the browser
and sends them to the Bambu Lab A1 mini. It lives at `https://pancake.home.finnes.dev`
behind the [private Gateway](../../network/private-gateway/README.md).

It has no accounts of its own. It listens on loopback, and the
[oauth2-proxy](../../../components/oauth2-proxy/README.md) sidecar is the only way in. To
let someone print, add them to `pancakeslicer.user` in Canaille.

## Setup

1. On the printer, turn on LAN Only mode and Developer Mode. Without both it refuses print
   commands.
2. In PancakeSlicer, add the printer with host `bambulab-a1-mini.home.arpa`, its serial
   number and its access code. Discovery can't see the printer from the pod network, so
   enter it by hand.

> [!NOTE]
> The printer's DNS name, the egress policy and the
> [router rule](../../../../docs/routeros-bgp-config.md#printer-access) all depend on its
> static DHCP lease.

Projects, profiles and the printer connection are not backed up. After a rebuild, add the
printer again and re-import your profiles.
