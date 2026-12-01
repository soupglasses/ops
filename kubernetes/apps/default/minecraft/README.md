<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: 0BSD
-->

# Minecraft

The heap starts below its maximum and G1 runs periodic idle collections, so memory
returns to the OS a few minutes after the server pauses with no players. Equal initial
and maximum heap sizes would prevent that. Backup quiescing flushes the world and
pauses automatic saving while VolSync takes its snapshot.
