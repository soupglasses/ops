<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>
SPDX-License-Identifier: MIT
-->

# Jellyfin

Jellyfin is at `https://jellyfin.home.finnes.dev`, behind the
[private Gateway](../../network/private-gateway/README.md). Server settings, libraries,
plugins and LDAP sign-in are all declared in `app/` and applied by the
[Jellyfin provider](../../crossplane-system/crossplane/providers/jellyfin). Make changes
there, not in the web UI, where the provider overwrites them.

## Sign-in

Add people to `media.jellyfin.user` in Canaille to let them in, or to
`media.jellyfin.admin` to make them administrators. If LDAP is down, use the recovery
administrator from the encrypted Secret.

People sign in with either their username or their email address. Keep email addresses
unique in the directory, or a sign-in can match the wrong account.

Crossplane generates the LDAP bind password. To rotate it, change `rotationID` on the
ServiceAccount.

## Plugins

Each plugin's version is pinned in `app/plugin.yaml`. The provider installs it and
restarts Jellyfin. Jellyfin's own plugin updates are turned off, so bump versions in that
file.

A plugin that calls an external API on a port other than 80 or 443 needs its own egress
rule in `app/ciliumnetworkpolicy.yaml`.

## No backups

Neither the configuration nor the media is backed up. A fresh configuration volume
starts an empty server, and the provider sets it up again. The media only survives as long
as the [NAS pool](../../../../docs/media-storage.md) does.
