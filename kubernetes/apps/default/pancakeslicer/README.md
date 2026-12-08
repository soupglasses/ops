<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: MIT
-->

# PancakeSlicer

[PancakeSlicer](https://github.com/ZimengXiong/PancakeSlicer) slices models in the
browser and sends prints to the Bambu Lab A1 mini. It is served at
`https://pancake.home.finnes.dev` through the
[private Gateway](../../network/private-gateway/README.md).

PancakeSlicer has no accounts of its own, so it listens on loopback and the
[oauth2-proxy](../../../components/oauth2-proxy/README.md) sidecar is the only way in.
Members of `pancakeslicer.user` may sign in; manage that membership in Canaille.

## Setup

Put the printer in LAN Only mode with Developer Mode enabled. Then add it in PancakeSlicer
with host `bambulab-a1-mini.home.arpa`, its serial number and its access code. Discovery
does not work from the pod network.

> [!NOTE]
> The printer's DNS name, the egress policy and the
> [router rule](../../../../docs/routeros-bgp-config.md#printer-access) all follow its
> static DHCP lease.

## Data

The data volume holds projects, profiles and the printer connection, including its access
code. It is not backed up: after a rebuild, add the printer again and re-import profiles.
