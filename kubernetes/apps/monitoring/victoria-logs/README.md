<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: 0BSD
-->

# VictoriaLogs

VictoriaLogs stores the cluster's container logs and the node's systemd journal. Vector
collects them on the node, parses them and ships them here. VictoriaLogs has no
authentication, so its API is only reachable from the monitoring and log-collection
namespaces.

Grafana reads it through the `VictoriaLogs` datasource, which needs the
`victoriametrics-logs-datasource` plugin installed in the Grafana deployment.

## Data

Logs are not backed up. A clean rebuild starts with an empty volume, and Vector resumes
from the journal and container log files still on the node.

## Searchable fields

Vector parses JSON, klog, logfmt and timestamped console lines, with app-specific parsers
for Jellyfin, Minecraft and OpenLDAP. Unrecognized text is kept as it is. Parser changes
apply to new entries only.

`level` is one of `critical`, `error`, `warning`, `info`, `debug`, `trace` or `unknown`.
Journal entries take it from `PRIORITY`. Other entries take it from an explicit `log.level`,
then a JSON `level` or `severity`, then a leading `WARN` or `WARNING` in the message. Gateway
access logs without an explicit severity take it from the HTTP status: 5xx is `error`, 4xx is
`warning`, anything else `info`.

Parsed application fields live under `log`, such as `log.logger`, `log.thread` and logfmt
keys like `log.module`. OpenLDAP connection statistics keep their result code in
`log.fields.err`.

```logsql
level:="error"
```

```logsql
"kubernetes.pod_labels.app.kubernetes.io/name":="openldap" "log.fields.conn":="1107"
```

```logsql
"kubernetes.pod_labels.app.kubernetes.io/name":="openldap" "log.fields.err":* NOT "log.fields.err":="0"
```

Parser fixtures are Vector tests next to the collector configuration. Run `vector test`
against the rendered configuration when changing a parser.
