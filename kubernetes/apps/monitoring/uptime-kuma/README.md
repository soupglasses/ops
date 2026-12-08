<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>
SPDX-License-Identifier: MIT
-->

# Status page

Uptime Kuma runs on satellite, outside the cluster, so the status page stays up when
Kubernetes is down. This namespace configures it through
[provider-uptimekuma](https://github.com/soupglasses/provider-uptimekuma).

To monitor an application, label its HTTPRoute:

```yaml
metadata:
  labels:
    uptimekuma.ops.finnes.dev/monitor: "true"
```

Routes on the public Gateway show up under "External", and routes on the private Gateway
under "Internal". Satellite reaches the private Gateway over its WireGuard link, so the
Internal checks fail if that link is down. Other checks, like the Minecraft
`GameMonitor`, join a group through `monitorRefs`.

> [!NOTE]
> Monitors are matched by name. Rename one and you get a new monitor. Remove a declaration
> and the old monitor stays in Kuma, history and all, until you delete it there.

The history itself lives on satellite, in the MariaDB `uptime_kuma` database and in
`/var/lib/uptime-kuma/data`. Keep both when you rebuild satellite, because nothing in this
repository can bring the history back.
