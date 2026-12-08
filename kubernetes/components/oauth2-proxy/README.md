<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: MIT
-->

# components/oauth2-proxy

Canaille sign-in for an application that has no login of its own. The component adds an
[oauth2-proxy](https://oauth2-proxy.github.io/oauth2-proxy/) sidecar on port 4180 to the
application's Deployments, registers a client in Canaille and declares the group that may
sign in. Manage that group's members in Canaille.

## Using the component

Set these in the app's `kustomize.yaml` under `postBuild.substitute`:

| Var | Default | Notes |
|---|---|---|
| `APP` | required | Names the client resource and the Secret `${APP}-oauth2-proxy`. |
| `OAUTH2_PROXY_CLIENT_ID` | required | `<namespace>.<app>`. |
| `OAUTH2_PROXY_USER_GROUP` | required | Who may sign in: `<app>.user` in `default`, otherwise `<namespace>.<app>.user`. |
| `OAUTH2_PROXY_SUBDOMAIN` | required | The app's hostname, without the cluster domain. |
| `OAUTH2_PROXY_UPSTREAM` | required | Where signed-in requests go, such as `http://127.0.0.1:8080`. |
| `OAUTH2_PROXY_DISPLAY_NAME` | `${APP}` | The name on Canaille's consent page. |

The application brings the rest:

- A Secret `${APP}-oauth2-proxy` with `client-secret` and `cookie-secret`. The cookie
  secret is 16, 24 or 32 bytes long.
- A namespace labelled `ops.finnes.dev/backend: directory`, and a dependency on
  `identity/ldap-system-users`.
- A Service, HTTPRoute and network policy that expose port 4180 instead of the app's own
  port. The policy also needs egress to the public Gateway's proxy pods on TCP 10443,
  since they serve `auth.${DOMAIN}` for sign-in.
- The app itself listening on loopback only, so the sidecar is the only way in.

For a setting only one app needs, add an `OAUTH2_PROXY_*` variable to an `oauth2-proxy`
entry under the Deployment's `initContainers`. The component merges it into the sidecar.
A health endpoint the kubelet has to reach without a session is the usual case:

```yaml
initContainers:
  - name: oauth2-proxy
    env:
      - name: OAUTH2_PROXY_SKIP_AUTH_ROUTES
        value: GET=^/healthz$$
```
