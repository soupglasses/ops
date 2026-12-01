# SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>
# SPDX-License-Identifier: MIT
"""Validate directory identity declarations after Flux substitution."""
import json
from pathlib import Path
import subprocess
import sys

# The spec field that becomes each kind's LDAP RDN value.
RDN_FIELDS = {'GroupOfNames': 'cn', 'ServiceAccount': 'cn', 'OAuth2Client': 'clientID'}


def verify(path):
    output = subprocess.run(['yq', 'eval-all', '-o=json', '-I=0', '.', str(path)],
                            capture_output=True, text=True, check=True).stdout
    objects = [json.loads(line) for line in output.splitlines() if line.strip()]
    identities = [obj for obj in objects if isinstance(obj, dict)
                  and obj.get('apiVersion') == 'ops.finnes.dev/v1alpha1' and obj.get('kind') in RDN_FIELDS]
    groups = {obj['spec']['cn'] for obj in identities if obj['kind'] == 'GroupOfNames'}
    errors = []
    for obj in identities:
        namespace, spec = obj['metadata']['namespace'], obj['spec']
        name = f"{obj['kind']} {namespace}/{obj['metadata']['name']}"
        # provider-ldap refuses shared-backend entries outside their namespace's prefix.
        if spec.get('backendRef', {}).get('kind', 'ClusterProviderConfig') == 'ClusterProviderConfig':
            value = spec[RDN_FIELDS[obj['kind']]]
            if not value.lower().startswith(namespace + '.'):
                errors.append(f'{name}: {value} must start with {namespace}.')
        for group in spec.get('allowedGroups', []):
            if group not in groups:
                errors.append(f'{name}: allowed group {group} is not declared')
    if errors:
        sys.exit('\n'.join(errors))
    print('Directory identity naming and group references passed')


if __name__ == '__main__':
    verify(Path(sys.argv[1]))
