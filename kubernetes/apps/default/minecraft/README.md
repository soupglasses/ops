<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: 0BSD
-->

# Minecraft

Players connect to `mc.finnes.dev`. Voice chat uses the same address over UDP, on the
shared public address described in the [public Gateway](../../network/public-gateway/README.md).
RCON is only reachable from pods in `default`.

When the last player leaves, the server stops ticking the world and the JVM hands unused
heap back to the host. On the [application dashboard](https://grafana.finnes.dev/d/application-overview)
that shows up as memory falling over several minutes. It won't drop to a fixed size.

## Backups

The world is backed up with [VolSync](../../../components/volsync/README.md). Before each
snapshot the server flushes the world over RCON and turns autosave off until the snapshot
is done. After a rebuild, the server waits for its world to be restored before it starts.
