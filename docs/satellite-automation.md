<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>
SPDX-License-Identifier: 0BSD
-->

# Satellite

Satellite is a separate host that serves the public status page, so the page stays up
when `nas` and Kubernetes are down. It also runs the automation bot. The
[`soupbot_runtime` role](../ansible/roles/soupbot_runtime/README.md) sets up the bot's
GitHub access, commit signing and the ACME challenge permissions. Run it on satellite
itself:

```bash
task ansible:satellite
```

This page covers what the role doesn't: the credentials you hold by hand, checking the
bot, certificate renewal, and what a rebuild needs.

- [Credentials](#credentials)
- [Checking the bot](#checking-the-bot)
- [Certificate renewal](#certificate-renewal)
- [Rebuilding satellite](#rebuilding-satellite)

## Credentials

The bot has two private keys with separate purposes:

- The SSH signing key, `~/.ssh/soupbot_signing` of the automation user. Its public key
  must match the repository's `.allowed_signers`.
- The PEM key of the `soupbot-ai` GitHub App, sealed with systemd-creds at
  `/etc/credstore.encrypted/soupbot-github-app-private-key`.

> [!WARNING]
> Keep an encrypted copy of both keys off satellite. The sealed credential only decrypts
> on this machine, so it can't rebuild a lost host.

Keep private keys and tokens out of Git and logs, and don't print `oidc-token` output.

The status page's Uptime Kuma login is in the encrypted `kuma-credentials` Secret. Never
decrypt it to recover the login. Use the copy you hold separately, or provision a new
credential.

## Checking the bot

Use `gh` from the normal `PATH`. It's a wrapper that fetches a fresh App token for every
command and fails if the broker is down. Check which account it acts as:

```bash
gh api graphql -f 'query={ viewer { login } }' --jq .data.viewer.login
```

It must print `soupbot-ai[bot]`. Installation tokens can't call `GET /user`, so check
repository access through `installation/repositories`, and request a new token after
changing which repositories the App is installed on.

> [!IMPORTANT]
> If the bot lacks a permission, fix the App installation or ask the owner. Never switch
> to a human account.

The owner may have to create a new personal-account repository in GitHub's UI before the
bot can push to it.

To test the signing defaults, make an empty commit in a throwaway repository and run
`git verify-commit` on it. Don't add test commits to this repository.

## Certificate renewal

`lego-renew@.service` renews the status page certificate daily from its timer. Nginx
serves the HTTP-01 challenges from `/var/www/acme/.well-known/acme-challenge` over IPv4
and IPv6.

> [!CAUTION]
> Never make the private keys readable or loosen the renewal unit's umask to fix
> challenge access. The role's drop-in already gives the challenge directory nginx's
> group.

After changing nginx or the renewal setup:

1. Serve a temporary challenge file and fetch it over both IPv4 and IPv6. Resolve through
   public DNS if `/etc/hosts` hides one address family.
2. Remove the file.
3. Check the result of the renewal service and the certificate nginx serves.

## Rebuilding satellite

The role doesn't install these, so restore or provision them first:

- nginx, lego, the lego account and certificate data in `/var/lib/lego`, and the A and
  AAAA records for the status domain.
- Uptime Kuma and its MariaDB database. See the
  [status page README](../kubernetes/apps/monitoring/uptime-kuma/README.md) for what to
  keep.

Then pass the off-host copies of the two private keys to the role. On a fresh host it
needs both:

```bash
task ansible:satellite -- \
  -e soupbot_runtime_signing_key_source=<path> \
  -e soupbot_runtime_github_app_key_source=<path>
```
