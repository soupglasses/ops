<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>
SPDX-License-Identifier: MIT
-->

# Status page

Uptime Kuma runs on satellite, outside the cluster, so the public status page keeps
working when Kubernetes is down. This namespace configures it through
[provider-uptimekuma](https://github.com/soupglasses/provider-uptimekuma).

To monitor an application, label its HTTPRoute `uptimekuma.ops.finnes.dev/monitor: "true"`.
Routes on the public Gateway appear under "External" and routes on the private Gateway
under "Internal"; satellite reaches the private Gateway over its WireGuard link. Other checks, such as the Minecraft `GameMonitor`, join a group through
`monitorRefs`.

> [!NOTE]
> Monitors are matched by name. Renaming one creates a new monitor, and removing a
> declaration leaves the old monitor and its history in Kuma until you delete it there.

## Data

History lives on satellite, in the MariaDB `uptime_kuma` database and
`/var/lib/uptime-kuma/data`. Preserve both when rebuilding satellite; the declarations
here do not restore history.
