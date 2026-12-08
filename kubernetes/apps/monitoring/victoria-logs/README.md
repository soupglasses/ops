<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: 0BSD
-->

# VictoriaLogs

VictoriaLogs keeps the cluster's container logs and the node's systemd journal. Vector
collects them on the node, parses them and sends them here. VictoriaLogs has no access
control of its own, so only the monitoring and log-collection namespaces can reach its API.

Grafana reads it through the `VictoriaLogs` datasource. That needs the
`victoriametrics-logs-datasource` plugin installed in the Grafana deployment.

Logs are not backed up. A rebuilt cluster starts with an empty volume, and Vector picks up
whatever journal and container log files are still on the node.

## Searchable fields

Vector understands JSON, klog, logfmt and timestamped console lines, plus app-specific
formats for Jellyfin, Minecraft and OpenLDAP. Text it doesn't recognise is kept as it is.
Parser changes only apply to new entries.

`level` is always one of `critical`, `error`, `warning`, `info`, `debug`, `trace` or
`unknown`. Where it comes from:

1. Journal entries use only `PRIORITY`.
2. Otherwise an explicit `log.level` wins, then a JSON `level` or `severity`, then a
   message starting with `WARN` or `WARNING`.
3. Gateway access logs with no explicit severity use the HTTP status: 5xx is `error`, 4xx
   is `warning`, anything else is `info`.

Parsed fields go under `log`, like `log.logger`, `log.thread` or a logfmt key such as
`log.module`. OpenLDAP connection statistics keep their result code in `log.fields.err`.

To search, pick `VictoriaLogs` in Grafana's Explore and write
[LogsQL](https://docs.victoriametrics.com/victorialogs/logsql/). Field names with dots or
slashes, like Kubernetes labels, need quotes. Some queries to start from:

```logsql
level:="error"
```

```logsql
kubernetes.pod_namespace:="default" "kubernetes.pod_labels.app.kubernetes.io/name":="minecraft"
```

A bare word or phrase searches the message:

```logsql
"kubernetes.pod_labels.app.kubernetes.io/name":="minecraft" "error"
```

```logsql
"kubernetes.pod_labels.app.kubernetes.io/name":="openldap" "log.fields.conn":="1107"
```

```logsql
"kubernetes.pod_labels.app.kubernetes.io/name":="openldap" "log.fields.err":* NOT "log.fields.err":="0"
```

The parsers have Vector tests next to the collector configuration. When you change one, run
`vector test` against the rendered configuration.
