<!--
SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>

SPDX-License-Identifier: 0BSD
-->

# Working in ops

Git and Flux own durable production state. Work in an isolated worktree, preserve
unrelated changes, and stage explicit paths.

## Desired end state

- Services must converge automatically from an empty installation to their declared
  state using Git, external backups and the minimum documented recovery credentials.
  Prove fresh installation and recovery, including configuration and usable data.
- Prefer typed, declarative APIs for application settings and identities. Reuse
  Terraform providers through Crossplane Upjet, compositions and CRDs where useful.
  Use Components, templating and native Helm tests to share platform behavior.
  Keep implementation workarounds inside the platform, out of application declarations.
- Apply file-based configuration at startup. Make Flux changes take effect through
  native reloads or workload rollouts without manual intervention. Use generated
  ConfigMap names or equivalent change tracking when a restart is needed.
- Use the shared LDAP identities and SSO where supported. Applications must not
  maintain independent human account lists. A first-configuration or recovery
  administrator is an explicit exception. Prefer directory-backed service identities.
- Restore backed-up state automatically from S3 through VolSync when local data is
  absent. Block startup until recovery and required image pulls complete. Declare
  intentional fresh initialization and cost-versus-rebuild exceptions explicitly:
  Jellyfin configuration and media have no backups because rebuilding is cheaper,
  and VictoriaMetrics and VictoriaLogs have none because monitoring history is
  disposable.
- Pin deployable artifacts and automate updates with Renovate. Validate behavior
  through the real application interfaces, not duplicated versions or snapshots
  of today's deployment.

## Manifest filenames

Name Kubernetes YAML files after their lowercase resource kind, such as
`prometheusrule.yaml`, `pluginsettings.yaml`, or `systemconfiguration.yaml`.
For files containing related kinds from one API group, use the relevant segment
of `apiVersion`, such as `rbac.yaml` for Role and RoleBinding resources in
`rbac.authorization.k8s.io/v1`.
Split unrelated kinds into separate files and combine resources of the same kind
within a directory. Use `kustomize.yaml` for Flux Kustomizations, keeping
`kustomization.yaml` for Kustomize build configuration. Keep required tool-generated
filenames and the `.sops.yaml` suffix. Name patches after their target kind with a
`-patch` suffix.

## Documentation and follow-up work

A README gives a short overview of what the component is and where it is reached, then
only what is specific to this system: setup outside Git, credentials handled by hand,
backups and recovery, and sharp edges that can lose data or access. `docs/` holds what
spans several components, such as bootstrap, cluster operations and the network.

Write only what stays true when the code changes:

- Leave out what the manifests, playbooks or `task --list` already say, such as versions,
  pins, sizes, ports, file lists and settings.
- Leave out history, status, justifications and explanations of how Flux, Helm or
  Kubernetes work in general.
- Put a reason tied to one setting, a workaround or a wait for an upstream fix in a
  comment at that setting, linking the upstream issue or documentation page. Explain a
  dashboard panel in its Grafana description.
- Write procedures as numbered steps with their commands in code blocks, and mark what
  can lose data or access with a GitHub alert. A shared procedure shows one general
  command; an application that needs other inputs gets a one-line comment in that code
  block and the details in its own README. Run every command you document.
- Use a diagram or a table where prose would repeat itself.

Track unfinished work in GitHub issues. Search the open issues before opening one. Close
an issue with a comment saying why once the work is done or it no longer matches the
repository; never delete one.

## Delivery and verification

- Use `mise exec -- ...` for tools managed by the repository's Mise configuration.
  Run other commands, including `git` and `gh`, directly.
- For manifest changes, run `task flate:test` and inspect `task flate:diff` before
  shipping. Use `BASE=origin/main` when comparing a branch. These tasks align local
  rendering with CI, including CRDs and the Kubernetes version.
- Format changed YAML with `yamlfmt`. Pass the configured pre-commit checks, and
  preserve SPDX notices. Match neighboring licenses for new files using
  `task license:0bsd FILE=...` or `task license:mit FILE=...`.
- For pull requests, wait with `gh pr checks <n> --watch --interval 30`, then fetch
  the current head, results, comments, and Flux Local diff. Base the verdict on that
  head and evidence relevant to the change.
- Push production changes to `main`, reconcile with `task flux:reconcile`, and verify
  the affected application live. Keep branch preparation distinct from deployment.
- Remove temporary verification resources and leave the end state Flux-managed.
  Record actionable follow-up findings in GitHub issues.
- Before removing a file, task or resource as unused, show that nothing references it
  and check the live state it depends on. A vendored copy exists because upstream does
  not provide it in this setup; its `.license` file names the source.
- When an Ansible role stops managing a file, unit or package, remove the leftover from
  the live host once by hand rather than keeping a cleanup task in the role.
- A test that no CI job or pre-commit hook runs checks nothing. Wire a new test into CI,
  or run it yourself and say so.
- Alert rules and scrape objects need the label `monitoring.finnes.dev/enabled: "true"`;
  VictoriaMetrics ignores them without it.

## Data and access

Backed-up application data must survive a clean rebuild from Git, off-cluster backups,
and independently held recovery keys. For changes affecting recovery, preserve a rollback
copy until restored application contents have been validated. Use the
[VolSync contract](kubernetes/components/volsync/README.md) and its
[restore procedure](kubernetes/components/volsync/README.md#recovery-from-the-backup-repository)
for recovery changes.
Use native database recovery where a volume copy cannot provide consistency.
Backups must be well formed and simple to restore; add no scheduled checks, test
frameworks or other verification beyond that without the owner's approval.

Use the credentials assigned to the current runtime. Mise defaults `KUBECONFIG` to
`.secure/kubeconfig`; when using an externally supplied credential, select it after
mise loads the project environment:
`mise exec -- env KUBECONFIG=<assigned-path> kubectl ...`.

Tasks that decrypt credentials, listed in the
[Ansible README](ansible/README.md#credentials), and `task volsync:restic` are run by the
owner. Hand over the exact command and what it will change.

Keep `.secure/` and its contents unread. Existing `.sops.yaml` files are user-managed:
if one needs editing, ask the user to make the change and wait for confirmation.
Never decrypt, rotate, view plaintext, or copy values from existing secrets. A new
secret may be encrypted exactly once with
`sops --encrypt --in-place <new-file>.sops.yaml`; this is the only permitted SOPS
operation. User-edited secrets may be committed after confirming their values remain
encrypted. Secret names, key names, and opaque encrypted blobs may be inspected.

## CI and optional skills

Pin GitHub Actions to full commit digests. Keep workflow permissions explicit and
restrict write operations to trusted contexts.

Project skills live in `.agents/skills/`. Use one when the owner asks for it, by name or
with `$<name>`.
