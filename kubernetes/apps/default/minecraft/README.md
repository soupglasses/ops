<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: 0BSD
-->

# Minecraft

The server is reachable at `mc.finnes.dev`, with voice chat on the same address over UDP.
Both share the public service address described in the
[public gateway](../../network/public-gateway/README.md). RCON is only reachable from
pods in `default`.

While no players are online, the server pauses world ticking and the JVM returns unused
heap to the host. Expect idle memory on the
[application dashboard](../../../../docs/application-dashboard.md) to fall over several
minutes after the last player leaves, not to a fixed size.

## Data

The world is backed up with [VolSync](../../../components/volsync/README.md). Before each
snapshot, the server flushes the world over RCON and stops autosaving until the snapshot
is taken. The server does not start until its world has been restored.
