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
    objects = [obj for obj in objects if isinstance(obj, dict)]
    identities = [obj for obj in objects
                  if obj.get('apiVersion') == 'ops.finnes.dev/v1alpha1' and obj.get('kind') in RDN_FIELDS]
    backends = {obj['metadata']['name']: obj['spec'] for obj in objects
                if obj.get('apiVersion') == 'ldap.finnes.dev/v1beta1' and obj.get('kind') == 'ClusterProviderConfig'}
    namespaces = {obj['metadata']['name'] for obj in objects if obj.get('kind') == 'Namespace'}
    namespaces |= {obj['metadata']['namespace'] for obj in objects if obj['metadata'].get('namespace')}
    groups = {obj['spec']['cn'] for obj in identities if obj['kind'] == 'GroupOfNames'}
    errors = []
    for obj in identities:
        namespace, spec = obj['metadata']['namespace'], obj['spec']
        name = f"{obj['kind']} {namespace}/{obj['metadata']['name']}"
        backend = spec.get('backendRef', {'kind': 'ClusterProviderConfig', 'name': 'directory'})
        # provider-ldap refuses shared-backend entries outside their namespace's prefix,
        # unless the backend lists the namespace and the name claims no other namespace.
        if backend.get('kind', 'ClusterProviderConfig') == 'ClusterProviderConfig':
            value = spec[RDN_FIELDS[obj['kind']]].lower()
            unprefixed = namespace in backends.get(backend['name'], {}).get('unprefixedNamespaces', [])
            if not value.startswith(namespace + '.'):
                if not unprefixed:
                    errors.append(f'{name}: {value} must start with {namespace}.')
                elif value.split('.')[0] in namespaces:
                    errors.append(f'{name}: {value} must not start with a namespace name')
        for group in spec.get('allowedGroups', []):
            if group not in groups:
                errors.append(f'{name}: allowed group {group} is not declared')
    if errors:
        sys.exit('\n'.join(errors))
    print('Directory identity naming and group references passed')


if __name__ == '__main__':
    verify(Path(sys.argv[1]))
