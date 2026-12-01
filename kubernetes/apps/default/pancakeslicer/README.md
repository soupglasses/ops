<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: MIT
-->

# PancakeSlicer

[PancakeSlicer](https://github.com/ZimengXiong/PancakeSlicer) slices models in the
browser and sends prints to the Bambu Lab printer. It has no accounts and serves even
the camera stream unauthenticated, so it listens on loopback and the
[oauth2-proxy component](../../../components/oauth2-proxy/README.md) is the only way
in. Manage who may sign in through the `pancakeslicer.user` group in Canaille.

The printer must be in LAN Only mode with Developer Mode enabled. Discovery cannot
reach it from the pod network, so add it in the interface by host
`bambulab-a1-mini.home.arpa`, serial number and access code. That name, the egress
policy and the [router rule](../../../../docs/routeros-bgp-config.md#ops-scripts)
follow the printer's static DHCP lease.

The data volume is not backed up: after a rebuild, add the printer again and re-import
profiles.
