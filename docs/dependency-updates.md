<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: 0BSD
-->

# Dependency updates

Renovate proposes updates for the pins in this repository, following `.renovaterc.json5`.
Flux applies what you merge. This page covers the updates that need more from you than a
look at the diff.

- [Reviewing a proposal](#reviewing-a-proposal)
- [Upgrading Flux](#upgrading-flux)
- [Changing the Renovate configuration](#changing-the-renovate-configuration)

## Reviewing a proposal

For every proposal, read the release notes, including schema and storage changes, and
check the rendered diff:

```bash
task flate:test
task flate:diff BASE=origin/main
```

Some groups need more:

- An RKE2 proposal only changes the pin. The node keeps its installed version until you
  run the upgrade in [RKE2 operations](rke2-operations.md#upgrading-rke2), which also
  covers the Cilium release bundled with it. Upgrade one Kubernetes minor at a time.
- For Envoy Gateway and Gateway API, check the proposed Gateway API version against Envoy
  Gateway's [compatibility matrix](https://gateway.envoyproxy.io/news/releases/matrix/).
  Renovate groups the two, but that doesn't make them compatible.
- A Jellyfin plugin update restarts Jellyfin when you merge it.
- Renovate doesn't track Minecraft's game version, Fabric or the mods in the HelmRelease
  values. Upgrade those together, separately from the server image.

## Upgrading Flux

Renovate skips `kubernetes/clusters/*/flux-system/`. To upgrade Flux:

1. Install the Flux CLI version you want.
2. Before a minor upgrade, run `flux migrate` so no object is left stored in an API
   version the new release drops.
3. Regenerate `gotk-components.yaml` with `flux install --export`, keeping the same
   components, and review the RBAC and CRD changes.

`task flux:install` and `task flux:bootstrap` apply the committed manifests. They don't
pick a newer release.

## Changing the Renovate configuration

Validate the file and do a local extraction with Renovate's CLI and a Node runtime it
supports:

```bash
renovate-config-validator .renovaterc.json5
renovate --platform=local --dry-run=extract
```

Extraction needs no cluster credentials. Lookups against GitHub releases need GitHub
authentication.

## References

- [Release attachment checksums](https://docs.renovatebot.com/modules/datasource/github-release-attachments/), used for the RKE2 archive checksum
- [Tag commit digests](https://docs.renovatebot.com/modules/datasource/github-tags/)
- [Mise manager](https://docs.renovatebot.com/modules/manager/mise/)
