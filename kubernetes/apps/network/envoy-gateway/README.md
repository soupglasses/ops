<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: 0BSD
-->

# Envoy Gateway

Envoy Gateway implements Gateway API for the [public](../public-gateway/README.md)
and [private](../private-gateway/README.md) Gateways. Both use the `envoy`
GatewayClass. The controller runs in `network` and deploys each Gateway's proxy
Deployment and LoadBalancer Service into the same namespace under the Gateway's
name, so `service/public` and `service/private` carry the VIPs.

## Proxy settings

`app/envoyproxy.yaml` holds the settings both proxies share: a Cilium BGP
LoadBalancer with `Cluster` traffic policy, no NodePorts, and JSON access logs on
stdout. Each Gateway references its own EnvoyProxy through
`spec.infrastructure.parametersRef`, which merges onto the shared one: the public
proxy adds dual-stack listeners and the private proxy adds the trusted source
ranges. Labels and annotations under `spec.infrastructure` reach the generated
Service, which is how LB IPAM and BGP select it.

The ClientTrafficPolicy in `app/clienttrafficpolicy.yaml` applies to every Gateway
in `network`. It offers the hybrid post-quantum key exchange `X25519MLKEM768` first
and keeps `X25519` and `P-256` for clients without it. Check a listener with:

```sh
openssl s_client -connect auth.finnes.dev:443 -servername auth.finnes.dev \
  -groups X25519MLKEM768 -brief </dev/null
```

The output names `X25519MLKEM768` as the negotiated group. OpenSSL 3.5 or later is
required on the client.

## Policy

Envoy listens on the listener port plus 10000, so HTTPS reaches the proxy pods on
TCP 10443. `app/ciliumnetworkpolicy.yaml` limits proxy egress to DNS, the
controller's xDS port and the published backend ports. Frontend policies admit the
proxy pods by their `app.kubernetes.io/component: proxy` and
`app.kubernetes.io/managed-by: envoy-gateway` labels. A pod that signs in through
`auth.finnes.dev` needs egress to the public proxy on TCP 10443. Adding an endpoint
requires its certificate hostname, HTTPRoute, backend allowance in the proxy policy
and frontend policy in the same change.

## Logs

Vector recognizes proxy access logs by the pod labels and adds `gateway` and
`gateway_namespace` from the owning Gateway labels. It derives severity from HTTP
status when no explicit severity is present. The Application overview dashboard
matches upstream pod addresses to show access logs for the selected apps. A rejected
log formatter can stop a listener while the Gateway still reports Programmed, so
validate format changes against the proxy's Envoy version.

## CRDs and upgrades

The `gateway-api-crds` Kustomization installs the standard Gateway API CRDs and the
Envoy Gateway CRDs from pinned upstream release files. The Envoy Gateway CRDs
outgrow the 1 MiB Secret in which Helm stores a release, so they are not installed
through a chart, and the controller chart installs no CRDs. Renovate proposes Envoy Gateway and
Gateway API updates together; check the pair against the
[compatibility matrix](https://gateway.envoyproxy.io/news/releases/matrix/) before
merging.

On a clean cluster Flux installs the CRDs before the controller, and the Gateways
wait for the controller. The proxies hold no application data, and cert-manager
reissues their certificates with the independently recoverable DNS credentials.

## References

- [EnvoyProxy API](https://gateway.envoyproxy.io/docs/api/extension_types/#envoyproxy)
- [ClientTrafficPolicy TLS settings](https://gateway.envoyproxy.io/docs/api/extension_types/#clienttlssettings)
- [Gateway namespace deployment mode](https://gateway.envoyproxy.io/docs/tasks/operations/deployment-mode/)
