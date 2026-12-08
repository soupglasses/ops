<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>
SPDX-License-Identifier: MIT
-->

# Jellyfin

Jellyfin is served at `https://jellyfin.home.finnes.dev` through the
[private Gateway](../../network/private-gateway/README.md). Its server settings,
libraries, plugins and LDAP sign-in are declared in `app/` and applied by the
[Jellyfin provider](../../crossplane-system/crossplane/providers/jellyfin). Change them
in the manifests, not in the web UI.

## Sign-in

Members of `media.jellyfin.user` may sign in with their directory account, and members of
`media.jellyfin.admin` are administrators; manage both in Canaille. Crossplane generates
the LDAP bind password. Change the ServiceAccount's `rotationID` to rotate it. The
recovery administrator in the encrypted Secret works without LDAP.

## Plugins

`app/plugin.yaml` pins each plugin's version. The provider installs it and restarts
Jellyfin, and Jellyfin's own plugin updates are disabled. A plugin that calls an external
API on a port other than 80 or 443 needs an egress rule in `app/ciliumnetworkpolicy.yaml`.

## Data

Neither the configuration volume nor the media is backed up. A new configuration volume
starts an empty server that the provider configures again. The media survives only with
the [NAS pool](../../../../docs/media-storage.md).
