<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: 0BSD
-->

# Envoy Gateway

Envoy Gateway runs both the [public](../public-gateway/README.md) and the
[private](../private-gateway/README.md) Gateway. Each Gateway gets its own proxy and
LoadBalancer Service in `network`, named after the Gateway, so the addresses are on
`service/public` and `service/private`.

`app/envoyproxy.yaml` has the settings both proxies share. Each Gateway merges its own
EnvoyProxy on top. Labels under a Gateway's `spec.infrastructure` are copied to its
Service, and that is how the address pool and BGP find it.

TLS offers the post-quantum key exchange `X25519MLKEM768` first. You can check a listener
with OpenSSL 3.5 or newer:

```sh
openssl s_client -connect auth.finnes.dev:443 -servername auth.finnes.dev \
  -groups X25519MLKEM768 -brief </dev/null
```

The output should name `X25519MLKEM768` as the group.

## Adding an endpoint

The proxies listen on the listener port plus 10000. HTTPS therefore reaches them on TCP
10443, not 443. A new endpoint needs all of these in the same change:

1. Its certificate hostname and HTTPRoute.
2. On the public Gateway, its hostname in the HTTP-to-HTTPS redirect route.
3. An egress rule for its backend pods and port in the proxy policy,
   `app/ciliumnetworkpolicy.yaml`.
4. A frontend policy that admits the proxy pods by their
   `app.kubernetes.io/component: proxy` and `app.kubernetes.io/managed-by: envoy-gateway`
   labels.

Pods that sign in through `auth.finnes.dev` also need egress to the public proxy on TCP
10443.

## Logs

Access logs are JSON on stdout. Vector tags them with `gateway` and `gateway_namespace`,
and the application dashboard shows them for whichever apps you select.

> [!WARNING]
> If Envoy rejects a log format, the listener can stop while the Gateway still says
> Programmed. Test format changes against the Envoy version the proxy runs.

## Upgrades

The Gateway API and Envoy Gateway CRDs come from pinned upstream files, installed by the
`gateway-api-crds` Kustomization rather than Helm. Renovate proposes Envoy Gateway and
Gateway API updates together. Before merging, check the pair against the
[compatibility matrix](https://gateway.envoyproxy.io/news/releases/matrix/).

## References

- [EnvoyProxy API](https://gateway.envoyproxy.io/docs/api/extension_types/#envoyproxy)
- [ClientTrafficPolicy TLS settings](https://gateway.envoyproxy.io/docs/api/extension_types/#clienttlssettings)
- [Gateway namespace deployment mode](https://gateway.envoyproxy.io/docs/tasks/operations/deployment-mode/)
