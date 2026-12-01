<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: MIT
-->

# Media storage

Media lives in its own ZFS dataset on `nas`, separate from Kubernetes PVCs, and is
exported over NFSv4 to the NAS and the trusted LANs. Jellyfin's libraries are
directories under `library/`. The settings are in `ansible/roles/media_storage/defaults/main.yml`.

```sh
task ansible:media:configure -- --check --diff
task ansible:media:configure
```

The role creates only the dataset and never destroys one. The dataset quota matches the
Kubernetes media PVC's request; change both together.

## Access

Writers share one group, and directories use setgid and default ACLs so new files stay
group-writable. Members of the host's `sudo` group are added to it. Application pods
need that group as a supplementary group. The NAS export client also maps squashed root
to that group, because Ubuntu's NFS `manage-gids` replaces a root CSI process's
supplementary groups.

```sh
sudo mount -t nfs -o vers=4.2,hard,nosuid,nodev nas.home.arpa:/srv/media/library /mnt/media
```

Write uploads under temporary names and rename completed files into place.

## Backups

Jellyfin's configuration and the media library have no off-site backups; rebuilding is
cheaper. On a replacement OS with surviving disks, the host role imports the pool and
remounts the dataset, and the retained NFS StorageClass rebinds the `library`
directory.
