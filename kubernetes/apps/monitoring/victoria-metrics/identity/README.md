<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>
SPDX-License-Identifier: MIT
-->

# Grafana sign-in

Grafana offers sign-in through Canaille at `https://grafana.finnes.dev`. Only members of
`monitoring.grafana.admin` can use it, and they become Grafana server administrators;
manage that membership in Canaille. The normal login page stays available, and the
`grafana-auth` Secret holds a local recovery administrator that works without Canaille.

## Grafana build

Grafana runs from the [soupglasses/grafana](https://github.com/soupglasses/grafana/releases)
fork, built from its `build/oidc-picture-release` branch. To roll back to stock Grafana,
remove the image override from the HelmRelease; users then sign in again.

## Testing

The fixture runs a disposable Grafana container against a synthetic provider and checks
sign-in, group and signature rejection, picture updates and the recovery login. It needs
Docker, PyYAML and cryptography. Set `GRAFANA_TEST_IMAGE` to the image in the
HelmRelease's `grafana.image` values:

```sh
GRAFANA_TEST_IMAGE=<registry>/<repository>:<tag> python3 -m unittest scripts/test_grafana_oidc.py
```
