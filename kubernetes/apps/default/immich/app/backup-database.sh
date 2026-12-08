#!/bin/bash
# SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>
# SPDX-License-Identifier: MIT
#
# Writes a database dump in the format and name of Immich's own backups, so its
# retention, restore page and restore.sh treat both the same way. The command and file
# name follow Immich's backup job:
# https://github.com/immich-app/immich/blob/v3.4.2/server/src/services/database-backup.service.ts
set -euo pipefail

version=$(psql "$DB_URL" --no-psqlrc --tuples-only --no-align --command 'SHOW server_version' | cut -d ' ' -f 1)
bin=/usr/lib/postgresql/$(cut -d . -f 1 <<<"$version")/bin
name=immich-db-backup-$(date +%Y%m%dT%H%M%S)-$(immich-admin version | tail -n 1)-pg$version.sql.gz
cd "$IMMICH_MEDIA_LOCATION/backups"

"$bin/pg_dump" "$DB_URL" --clean --if-exists | gzip --rsyncable >"$name.tmp"
mv "$name.tmp" "$name"
echo "Wrote $name"
