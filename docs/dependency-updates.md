<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: 0BSD
-->

# Dependency updates

Renovate owns the pins; its rules are in `.renovaterc.json5`. Flux applies merged
application changes, and node upgrades stay explicit maintenance through
`task ansible:upgrade`.

Review these before merging, since grouping cannot prove compatibility:

- RKE2 proposals never automerge. Cilium arrives inside them because RKE2 owns its
  chart. Follow [RKE2 operations](rke2-operations.md#maintenance).
- Gateway API and Envoy Gateway update together. Check Envoy Gateway's
  [compatibility matrix](https://gateway.envoyproxy.io/news/releases/matrix/).
- Minecraft's game version, Fabric and mods are a separate coordinated upgrade from
  its container image.

Some files are maintained by hand:

- `kubernetes/clusters/*/flux-system/` is excluded from Renovate. Upgrade Flux by
  regenerating `gotk-components.yaml` with the selected Flux CLI's
  `flux install --export`, and run `flux migrate` before a minor upgrade so no object
  stays stored in an API version the new release drops.
- `vector-k8s-monitoring.json` is a vendored dashboard with local query changes.
  Compare it with upstream when updating the VictoriaLogs chart.

Validate with `task flate:test` and `task flate:diff BASE=origin/main`. For Renovate
configuration changes, run `renovate-config-validator .renovaterc.json5`.
