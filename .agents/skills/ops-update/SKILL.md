---
name: ops-update
description: Run the dependency update cycle for this cluster and the Crossplane providers it owns, from sorting updates by risk to verifying them live. Use when asked to update, bump, or upgrade dependencies, images, charts, tools, or providers, or to work through the Renovate pull requests.
---

<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: 0BSD
-->

# Update dependencies

Ship the safe updates and leave the risky ones to the owner with what they need to decide.
[Dependency updates](../../../docs/dependency-updates.md) lists what particular
dependencies need.

## 1. Collect and sort

List the open Renovate pull requests here and in `soupglasses/provider-ldap`,
`provider-jellyfin` and `provider-uptimekuma`. Look for newer releases of what Renovate
does not track or is failing to update. Find the cause of each failed check. Set aside a
pull request that `main` already covers or that waits on an upstream release, and report
why.

Read the release notes between the two versions, then sort by effect, since a patch
release can still carry a migration:

- **Safe:** reverting the commit undoes it. Adapt manifests or code when it needs that.
- **Owner decides:** major versions, one-way data migrations, node or cluster downtime,
  anything in the backup path, forks that need a new build, and files the owner has
  uncommitted changes to in the main checkout, which a worktree does not show.

## 2. Commit

Make one commit per dependency. Use the title of its Renovate pull request as the subject,
or write one in the same format:

```
type(scope): update <kind> <name> ( <old> -> <new> )
```

| Change | Type |
|---|---|
| Major | `feat(scope)!` |
| Minor | `feat` |
| Patch | `fix` |
| Digest only | `chore` |
| GitHub Action, any size | `ci` |

| Dependency | Scope and kind |
|---|---|
| Image or OCI chart | `container`, `image` |
| Helm repository chart | `helm`, `chart` |
| Mise tool | `mise`, `tool` |
| GitHub release | `github-release`, `release` |
| GitHub Action | `github-action`, `action` |
| Go module | `deps`, `module` |
| Other | `deps`, `dependency` |

Shorten digests to seven characters. Add a body only for what the subject cannot say, such
as a security fix or an adapted setting:

```
fix(container): update image ghcr.io/soupglasses/provider-ldap ( v0.6.2 -> v0.6.3 )
```

## 3. Release the providers

Finish these before the commit here that pins the new version and digest.

1. Update the dependencies, run `generate.sh`, and review what it changed in the APIs and
   CRDs.
2. Push a branch, dispatch the `provider.yaml` workflow on it, and wait for its end-to-end
   tests to pass. Fix a failure at its cause before releasing.
3. Release from `main`. `provider-ldap` publishes when a `v*` tag is pushed. The others
   publish when the last commit pushed to `main` changes the version in
   `.github/release.yaml`. `provider-jellyfin` accepts changes to `main` only through a
   pull request.

## 4. Ship and verify

1. Run the checks in the dependency updates page, push a branch, and dispatch the
   workflows that cover the changed paths.
2. Push to `main` and run `task flux:reconcile`.
3. Confirm that every active Flux Kustomization and HelmRelease is ready, that providers
   and their managed resources are healthy, and that the updated applications respond.
4. Delete the branches and worktrees you made.

Report the versions now live, then each update left to the owner with its risk and the
next step.
