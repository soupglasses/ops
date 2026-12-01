<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>
SPDX-License-Identifier: 0BSD
-->

# Satellite

Satellite hosts the public status page independently of NAS and Kubernetes. Run
`task ansible:satellite` on satellite to converge the bot credential broker, Git
signing defaults and the ACME webroot permissions.

## Rebuilding satellite

Keep encrypted backups of these off the host, because a machine-bound systemd
credential alone cannot rebuild it:

- the bot signing key `~/.ssh/soupbot_signing`;
- the `soupbot-ai` GitHub App private key, which the broker reads from
  `/etc/credstore.encrypted/soupbot-github-app-private-key`;
- Uptime Kuma's MariaDB database `uptime_kuma` and `/var/lib/uptime-kuma/data`.

A new host also needs nginx, lego, the initial ACME account and certificate, and the
status domain's A and AAAA records before the role is useful.

## Bot access

Use `~/.local/bin/gh`, which takes tokens from the App broker. The actor is
`soupbot-ai[bot]`:

```bash
gh api graphql -f 'query={ viewer { login } }' --jq .data.viewer.login
```

Installation tokens do not support `GET /user`. When the bot lacks a permission, fix
the App installation or ask the owner; never fall back to a human account.

## Certificate renewal

Nginx serves HTTP-01 challenges from `/var/www/acme/.well-known/acme-challenge`. The
renewal unit runs with a restrictive umask for private keys, so the role makes the
challenge directory setgid `www-data`; nginx can then read challenge files. Do not
loosen the umask or key permissions to fix challenge access.
