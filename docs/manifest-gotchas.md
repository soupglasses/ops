<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>
SPDX-License-Identifier: 0BSD
-->

# Manifest gotchas

- Flux substitutes `${VAR}` after Kustomize renders, and Kustomize drops the quotes
  around a placeholder. `value: "${PORT:=25575}"` therefore becomes the integer
  `25575`, which server-side apply rejects for a string field. Write
  `value: !!str ${PORT:=25575}` or read the value through `configMapKeyRef`.
- Chart-created PVCs have their own names. To put a chart's data on a VolSync-managed
  PVC, point the chart at it with its `existingClaim` setting and disable the chart's
  own provisioning.
- `openebs-hostpath` cannot take CSI snapshots. VolSync's `copyMethod: Snapshot` needs
  `openebs-zfs`, or `openebs-zfs-data` for a `Retain` reclaim policy.
