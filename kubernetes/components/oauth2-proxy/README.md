<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: MIT
-->

# components/oauth2-proxy

Canaille sign-in for an application that has no login of its own. The component adds
an [oauth2-proxy](https://oauth2-proxy.github.io/oauth2-proxy/) sidecar on port 4180 to
the application's Deployment and registers the matching client with the directory.

## Use

Set these in the app's `kustomize.yaml` `postBuild.substitute`:

- `APP`: names the client and the Secret `${APP}-oauth2-proxy`.
- `OAUTH2_PROXY_CLIENT_ID`: `<namespace>.<app>`.
- `OAUTH2_PROXY_USER_GROUP`: the group whose members may sign in, `<app>.user` in
  `default`, otherwise `<namespace>.<app>.user`. Manage its membership in Canaille.
- `OAUTH2_PROXY_UPSTREAM`: where the sidecar forwards signed-in requests, such as
  `http://127.0.0.1:8080`.
- `OAUTH2_PROXY_DISPLAY_NAME` (optional, defaults to `${APP}`): the name Canaille shows
  on its consent page.

The application also provides:

- One HTTPRoute, a Service and a network policy that expose port 4180 in place of the
  application's own port. The component builds the sign-in redirect URL from the
  route's first hostname. The policy also allows egress to the public Gateway's proxy
  pods on TCP 10443, which serve `auth.${DOMAIN}` for sign-in.
- An application that listens on loopback only, so the sidecar is the single way in.
- A Secret `${APP}-oauth2-proxy` with the keys `client-secret` and `cookie-secret`.
  The cookie secret is 16, 24 or 32 bytes long.
- A namespace labelled `ops.finnes.dev/backend: directory`, and a dependency on
  `identity/ldap-system-users`.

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
