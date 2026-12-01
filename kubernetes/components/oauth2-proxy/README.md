<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: MIT
-->

# components/oauth2-proxy

Canaille sign-in for an application that has no login of its own. The component adds
an [oauth2-proxy](https://oauth2-proxy.github.io/oauth2-proxy/) sidecar to the
application's Deployment and registers the matching client with the directory.

## Resources

| File | Purpose |
|---|---|
| `kustomization.yaml` | Patches the `oauth2-proxy` sidecar, listening on port 4180, into every Deployment in the application. |
| `oauth2client.yaml` | Registers the client with Canaille and restricts it to the user group. |
| `groupofnames.yaml` | The group whose members may sign in. Manage its membership in Canaille. |

## Consuming app contract

Set these in the app's `kustomize.yaml` `postBuild.substitute`:

| Var | Default | Notes |
|---|---|---|
| `APP` | required | Names the client resource and the Secret `${APP}-oauth2-proxy`. |
| `OAUTH2_PROXY_CLIENT_ID` | required | `<namespace>.<app>`. |
| `OAUTH2_PROXY_USER_GROUP` | required | The group whose members may sign in: `<app>.user` in `default`, otherwise `<namespace>.<app>.user`. |
| `OAUTH2_PROXY_SUBDOMAIN` | required | The hostname the application is served at, without the cluster domain. |
| `OAUTH2_PROXY_UPSTREAM` | required | Where the sidecar forwards signed-in requests, such as `http://127.0.0.1:8080`. |
| `OAUTH2_PROXY_DISPLAY_NAME` | `${APP}` | The name Canaille shows on its consent page. |

The application also provides:

- A Secret `${APP}-oauth2-proxy` with the keys `client-secret` and `cookie-secret`.
  The cookie secret is 16, 24 or 32 bytes long.
- A namespace labelled `ops.finnes.dev/backend: directory`, and a dependency on
  `identity/ldap-system-users`.
- A Service, HTTPRoute and network policy that expose port 4180 in place of the
  application's own port. The policy also allows egress to the `identity/canaille`
  pods on TCP 8000: the Gateway admits a pod's request to `auth.${DOMAIN}` only when
  the pod may reach the backend behind it.
- An application that listens on loopback only, so the sidecar is the single way in.

Settings that only one application needs go in that application's Deployment, as
`OAUTH2_PROXY_*` environment variables on an `oauth2-proxy` init container entry. The
component merges them into the sidecar. A health endpoint the kubelet must reach
without a session is one example:

```yaml
initContainers:
  - name: oauth2-proxy
    env:
      - name: OAUTH2_PROXY_SKIP_AUTH_ROUTES
        value: GET=^/healthz$$
```
