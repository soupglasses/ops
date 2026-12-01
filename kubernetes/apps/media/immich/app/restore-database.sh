#!/bin/bash
# SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>
# SPDX-License-Identifier: MIT
#
# Restores the newest dump in the backups folder into a database that Immich has not
# initialised, before the server starts. Runs as the database superuser, because a dump
# drops and recreates the extensions it uses. The documented command-line restore:
# https://docs.immich.app/administration/backup-and-restore
set -euo pipefail

until pg_isready --quiet; do
    echo "Waiting for the database"
    sleep 5
done

# Thumbnails and encoded videos are not backed up. Immich refuses to start when a folder
# it has used lacks its marker file, so an empty volume is marked for regeneration.
for folder in thumbs encoded-video; do
    [ -e "$IMMICH_MEDIA_LOCATION/$folder/.immich" ] || touch "$IMMICH_MEDIA_LOCATION/$folder/.immich"
done

if [ "$(psql --no-psqlrc --tuples-only --no-align --command "SELECT to_regclass('public.system_metadata') IS NOT NULL")" = t ]; then
    echo "The database is initialised"
    exit 0
fi

dump=$(find "$IMMICH_MEDIA_LOCATION/backups" -maxdepth 1 -name 'immich-db-backup-*.sql.gz' -printf '%f\n' 2>/dev/null | sort | tail -n 1)
if [ -z "$dump" ]; then
    echo "No database dump; Immich initialises an empty database"
    exit 0
fi

echo "Restoring $dump"
gunzip --stdout "$IMMICH_MEDIA_LOCATION/backups/$dump" |
    sed "s/SELECT pg_catalog.set_config('search_path', '', false);/SELECT pg_catalog.set_config('search_path', 'public, pg_catalog', true);/g" |
    psql --no-psqlrc --single-transaction --set ON_ERROR_STOP=on --quiet --output /dev/null
echo "Restored $dump"
