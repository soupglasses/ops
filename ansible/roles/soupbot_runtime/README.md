<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>
SPDX-License-Identifier: 0BSD
-->

# Soupbot automation on satellite

Installs the GitHub App token broker, the Git credential helper, a `gh` wrapper that
fails closed, SSH commit signing and the ACME challenge permissions. It never falls
back to a human GitHub credential. See [satellite](../../../docs/satellite-automation.md).

On a fresh host, set `soupbot_runtime_signing_key_source` and
`soupbot_runtime_github_app_key_source` to independently held private keys on the
controller. The role installs the signing key in the user's `.ssh` directory and seals
the App key with systemd-creds; it never overwrites existing keys. The public signing
key must match the repository's `.allowed_signers`.
