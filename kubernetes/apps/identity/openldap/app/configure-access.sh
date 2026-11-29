#!/bin/sh
# SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>
# SPDX-License-Identifier: MIT
set -eu

# A terminating server or backup may still hold this PVC on the same node.
exec 9>/data/.slapd.lock
flock 9
exec 8>/data/.configuration.lock
flock 8
# Restored and existing directories keep the schema they were created with, and OpenLDAP
# cannot migrate it. slapmodify also saves definitions slapd cannot load, so only a copy
# that slaptest accepts replaces the schema file.
next=/data/config.next
rm -rf "$next"
cp -a /data/config "$next"
schema='cn=config/cn=schema/cn={4}oauth.ldif'
if ! awk '
    /^dn: / { print "dn: cn={4}oauth,cn=schema,cn=config\nchangetype: modify\nreplace: olcAttributeTypes"; next }
    /^objectClass: / || /^cn: / { next }
    /^olcObjectClasses: / && !classes++ { print "-\nreplace: olcObjectClasses" }
    { print }
' /source/oauth2-openldap.ldif | slapmodify -F "$next" -n 0 >/dev/null 2>&1 ||
    ! slaptest -F "$next" -u -Q >/dev/null 2>&1; then
    rm -rf "$next"
    echo 'Native OpenLDAP schema update failed; refusing startup' >&2
    exit 1
fi
mv "$next/$schema" "/data/config/$schema"
rm -rf "$next"
echo 'OpenLDAP schema applied'
if ! slapmodify -F /data/config -n 0 -l /source/access-policy.ldif >/dev/null 2>&1; then
    echo 'Native OpenLDAP access policy update failed; refusing startup' >&2
    exit 1
fi
echo 'OpenLDAP access policy applied'
