#!/bin/bash
# SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>
# SPDX-License-Identifier: MIT
#
# Restores the newest dump in the backups folder into a database that Immich has not
# initialised, before the server starts. Runs as the database superuser, because a dump
# drops and recreates the extensions it uses. The documented command-line restore:
# https://docs.immich.app/administration/backup-and-restore
#
# Thumbnails and encoded videos are not backed up, and the restored database still lists
# the old files, so only a forced run, the All button in Job Queues, creates them again:
# https://docs.immich.app/administration/jobs-workers
set -euo pipefail
trap 'exit 0' TERM

until pg_isready --quiet; do
    echo "Waiting for the database"
    sleep 5
done

# Immich refuses to start when a folder it has used lacks its marker file, so an empty
# volume is marked for regeneration.
for folder in thumbs encoded-video; do
    [ -e "$IMMICH_MEDIA_LOCATION/$folder/.immich" ] || touch "$IMMICH_MEDIA_LOCATION/$folder/.immich"
done

dump=
if [ "$(psql --no-psqlrc --tuples-only --no-align --command "SELECT to_regclass('public.system_metadata') IS NOT NULL")" = t ]; then
    echo "The database is initialised"
else
    shopt -s nullglob
    dumps=("$IMMICH_MEDIA_LOCATION"/backups/immich-db-backup-*.sql.gz)
    if [ ${#dumps[@]} -eq 0 ]; then
        echo "No database dump; Immich initialises an empty database"
    else
        dump=${dumps[-1]}
        echo "Restoring $dump"
        gunzip --stdout "$dump" |
            sed "s/SELECT pg_catalog.set_config('search_path', '', false);/SELECT pg_catalog.set_config('search_path', 'public, pg_catalog', true);/g" |
            psql --no-psqlrc --single-transaction --set ON_ERROR_STOP=on --quiet --output /dev/null
        echo "Restored $dump"
    fi
fi

# The startup probe starts the server once this file exists.
touch /tmp/started

if [ -n "$dump" ]; then
    server=http://localhost:2283
    until curl --silent --fail --output /dev/null "$server/api/server/ping"; do
        sleep 5
    done
    for job in thumbnailGeneration videoConversion; do
        until status=$(curl --silent --output /dev/null --write-out '%{http_code}' \
            --request PUT --header "x-api-key: $IMMICH_API_KEY" \
            --json '{"command":"start","force":true}' "$server/api/jobs/$job") &&
            [ "${status:0:1}" = 2 ]; do
            if [ "${status:0:1}" = 4 ]; then
                echo "Immich refused $job with HTTP $status; check the immich-recovery API key, then run $job with All in Job Queues" >&2
                break 2
            fi
            echo "Starting $job failed with HTTP $status; retrying"
            sleep 10
        done
        echo "Started $job for every asset"
    done
fi

sleep infinity &
wait
