<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: MIT
-->

# OpenLDAP

The directory restores from VolSync like other stateful apps. Each backup also holds
native exports at `backup/current/config.ldif` and `backup/current/directory.ldif`.
When a volume copy is not usable, import them into empty directories with the pinned
image: `slapadd -n 0` for the configuration, then `slapadd -n 1` for the directory.
Never import into the only known-good copy.

The administrator password lives in persisted `olcRootPW`. Rotating it means changing
that attribute as well as the Kubernetes Secret, then taking a fresh backup.
