<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>
SPDX-License-Identifier: MIT
-->

# Satellite status page

Uptime Kuma runs on satellite and continues probing and serving the public page
when Kubernetes is unavailable. This namespace declares its configuration through
the separately packaged `soupglasses/provider-uptimekuma` Crossplane provider.

To monitor an application, label its HTTPRoute `uptimekuma.ops.finnes.dev/monitor: "true"`.
`PublicStatusPage` adds an HTTP check for each hostname of the labelled routes on a
group's `gatewayRef`: the public Gateway fills "External", the private one
"Internal". Satellite reaches the private Gateway over its WireGuard link. Other
checks, such as the Minecraft `GameMonitor`, join a group through `monitorRefs`.

The provider adopts existing Kuma monitors by unique name, and the page keeps its
last configuration while a monitor is pending. Management policies omit `Delete`,
so removing a declaration leaves the remote monitor and its history in Kuma. The
normal Kuma login is in the local SOPS Secret, readable only by the provider.

Application data remains on satellite: the MariaDB `uptime_kuma` database and
`/var/lib/uptime-kuma/data` uploads. Preserve both when rebuilding satellite.
Restoring Kubernetes declarations alone does not restore historical samples.
