<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: MIT
-->

# Media storage

The media library lives on its own ZFS dataset, `zfspool/media`, mounted at `/srv/media`
on `nas` and shared over NFSv4. Jellyfin's libraries are the directories under
`library/`. This page covers configuring the share, mounting it from Linux, and what
survives a rebuild.

- [Configuring the host](#configuring-the-host)
- [Mounting from Linux](#mounting-from-linux)
- [Backups and rebuilds](#backups-and-rebuilds)

## Configuring the host

`site.yml` includes the media role. To converge only the media share, preview the change
and then apply it:

```bash
task ansible:media:configure -- --check --diff
task ansible:media:configure
```

The role only creates the `media` child dataset. It never creates a pool or destroys a
dataset, and it stops if the mountpoint is already taken or holds files the dataset would
hide. The NFS server won't start without the dataset mounted, so it can't export the empty
directory underneath.

The dataset quota bounds the media PVC's request. When you grow the library, raise
`media_storage_quota` and the `jellyfin-media` PVC request together.

## Mounting from Linux

The export accepts the NAS itself and the management networks in
`network_management_cidrs`. Only NFSv4 over TCP is served.

```bash
sudo mkdir -p /mnt/media
sudo mount -t nfs -o vers=4.2,hard,nosuid,nodev \
  172.21.71.10:/srv/media/library /mnt/media
```

To write, use a client account in the `media` group, GID 2000. The role adds the host's
`sudo` members to it, and they pick it up at their next login. Root on a client is
squashed and gets no special access.

> [!IMPORTANT]
> NFS trusts the numeric user and group IDs the client sends. Only add clients you
> control to the export.

When you add media, copy it under a temporary name and rename it into place once it's
complete, so nothing reads a partly written file.

A pod that writes to the share needs supplementary group 2000. Keep that separate from the
user and group of its configuration volume.

## Backups and rebuilds

> [!WARNING]
> The media library has no off-site backup. Local ZFS snapshots, if you take any, go with
> the pool. If the pool is lost, the media has to be obtained again.

On a replacement OS with the disks intact, the normal host setup imports the pool and the
media role mounts the dataset again. The `jellyfin-media` StorageClass always points at
the `library` directory and keeps it when a claim is deleted, so a recreated PVC picks up
the same files.
