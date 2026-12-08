<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: 0BSD
-->

# Envoy Gateway

Envoy Gateway runs the [public](../public-gateway/README.md) and
[private](../private-gateway/README.md) Gateways. Each Gateway's proxy and its
LoadBalancer Service are created in `network` under the Gateway's name, so
`service/public` and `service/private` carry the addresses.

`app/envoyproxy.yaml` holds the settings both proxies share, and each Gateway merges its
own EnvoyProxy on top. Labels under a Gateway's `spec.infrastructure` reach its Service,
which is how the address pool and BGP select it.

TLS offers the post-quantum key exchange `X25519MLKEM768` first. To check a listener,
with OpenSSL 3.5 or later:

```sh
openssl s_client -connect auth.finnes.dev:443 -servername auth.finnes.dev \
  -groups X25519MLKEM768 -brief </dev/null
```

## Adding an endpoint

The proxies listen on the listener port plus 10000, so HTTPS reaches them on TCP 10443. An
endpoint needs, in the same change:

- its certificate hostname and HTTPRoute;
- on the public Gateway, its hostname in the HTTP-to-HTTPS redirect route;
- an egress rule for its backend pods and port in the proxy policy,
  `app/ciliumnetworkpolicy.yaml`;
- a frontend policy admitting the proxy pods by their
  `app.kubernetes.io/component: proxy` and `app.kubernetes.io/managed-by: envoy-gateway`
  labels.

A pod that signs in through `auth.finnes.dev` needs egress to the public proxy on TCP
10443.

## Logs

Access logs are JSON on stdout. Vector tags them with `gateway` and `gateway_namespace`,
and the application dashboard shows them for the selected apps.

> [!WARNING]
> A log format Envoy rejects can stop a listener while the Gateway still reports
> Programmed. Test format changes against the proxy's Envoy version.

## Upgrades

The `gateway-api-crds` Kustomization installs both the Gateway API and Envoy Gateway CRDs
from pinned upstream files, not through Helm.
Renovate proposes Envoy Gateway and Gateway API updates together. Check the pair against
the [compatibility matrix](https://gateway.envoyproxy.io/news/releases/matrix/) before
merging.

## References

- [EnvoyProxy API](https://gateway.envoyproxy.io/docs/api/extension_types/#envoyproxy)
- [ClientTrafficPolicy TLS settings](https://gateway.envoyproxy.io/docs/api/extension_types/#clienttlssettings)
- [Gateway namespace deployment mode](https://gateway.envoyproxy.io/docs/tasks/operations/deployment-mode/)
