<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>
SPDX-License-Identifier: MIT
-->

# Jellyfin

Crossplane configures the server, libraries and LDAP plugin from the manifests in
`app/`, through the [Jellyfin provider](../../crossplane-system/crossplane/providers/jellyfin).
It generates the LDAP bind password; change the ServiceAccount's `rotationID` to rotate
it. Manage human membership in Canaille.

`app/plugin.yaml` pins plugin versions, and `app/scheduledtask.yaml` disables
Jellyfin's own *Update Plugins* triggers so only Git changes them. A plugin that calls
an external API on a port other than 80 or 443 needs an egress rule in
`app/ciliumnetworkpolicy.yaml`.

Neither the configuration PVC nor the NFS media volume is backed up; rebuilding costs
less. A new configuration PVC starts an empty installation that Crossplane configures
again. Removing the old backup history is tracked in
[backup cleanup](../../../../docs/jellyfin-backup-cleanup.md).
