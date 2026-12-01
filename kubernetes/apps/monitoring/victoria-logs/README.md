<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: 0BSD
-->

# VictoriaLogs

VictoriaLogs stores Kubernetes container logs and the node journal, collected by a
Vector DaemonSet. It has no authorization, so its API stays inside the cluster behind a
NetworkPolicy. It has no backups either: a rebuild starts empty, and logs lost with the
node are accepted as disposable.

`app/vector-k8s-monitoring.json` is the upstream chart's dashboard with its event-rate
panels changed to `e/s`. Keep that change when refreshing it from a new chart release.

## Searching

Vector parses JSON, klog, logfmt and timestamped console lines; parsed fields live under
`log`, and unrecognized text is kept as is. `level` is normalized to `critical`, `error`,
`warning`, `info`, `debug`, `trace` or `unknown`. Access logs take their level from the
HTTP status. Parser changes do not rewrite stored logs.

```logsql
level:="error"
```

```logsql
"kubernetes.pod_labels.app.kubernetes.io/name":="openldap" "log.fields.err":* NOT "log.fields.err":="0"
```

Parser fixtures are native Vector tests beside the collector configuration; run
`vector test` against the rendered configuration when changing formats.
