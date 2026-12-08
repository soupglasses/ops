<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>
SPDX-License-Identifier: MIT
-->

# Grafana sign-in

You can sign in to `https://grafana.finnes.dev` through Canaille if you're in
`monitoring.grafana.admin`. Everyone in that group becomes a Grafana server administrator,
so manage it in Canaille with that in mind.

The normal login page is still there. The `grafana-auth` Secret holds a local recovery
administrator for when Canaille is down.

## The Grafana image

Grafana runs from the [soupglasses/grafana](https://github.com/soupglasses/grafana/releases)
fork, built from its `build/oidc-picture-release` branch. To go back to stock Grafana,
remove the image override from the HelmRelease. Everyone signs in again afterwards.

## Testing

`scripts/test_grafana_oidc.py` starts a throwaway Grafana container against a fake identity
provider. It checks sign-in, rejection of the wrong group or signature, profile pictures and
the recovery login. You need Docker, PyYAML and cryptography. Point `GRAFANA_TEST_IMAGE` at
the image from the HelmRelease's `grafana.image` values:

```sh
GRAFANA_TEST_IMAGE=<registry>/<repository>:<tag> python3 -m unittest scripts/test_grafana_oidc.py
```
