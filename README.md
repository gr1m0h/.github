# gr1m0h/.github

Shared reusable workflows, the [Renovate preset](renovate-config.json), and
community health files for repositories under `gr1m0h`.

## Repository baselines

[public-repo-management](https://github.com/gr1m0h/public-repo-management) manages repository
settings, rulesets, and pull requests for security workflow callers, CODEOWNERS,
and Renovate configuration. Use its
[Distribute OSS settings workflow](https://github.com/gr1m0h/public-repo-management/actions/workflows/distribute.yml)
to preview and apply changes to a repository.

Start new repositories from [oss-template](https://github.com/gr1m0h/oss-template).
The caller templates in this repository are versioned inputs to public-repo-management.

## Reusable workflows

| Workflow | Purpose |
|----------|---------|
| `security.yml` | shared security checks selected by the caller |
| `codeql-go.yml` / `codeql-typescript.yml` | CodeQL |
| `dependency-review.yml` | PR dependency-diff review |
| `gitleaks.yml` | secret scan |
| `govulncheck.yml` | Go vulnerability scan |
| `npm-audit.yml` | npm audit |
| `osv-scanner.yml` | OSV scan (SARIF upload) |
| `actions-pin-lint.yml` | detect unpinned `uses:` refs |

Every third-party action is SHA-pinned and runs the `cicd-sensor` step first.

## Release

[tagpr](https://github.com/Songmu/tagpr) maintains the release PR. Merging it
pushes the next tag. Repositories can use the
[tagpr caller template](templates/caller-tagpr.yml.template) and pin the shared
workflow to a release commit. Keep each repository's `.tagpr` and set the
caller trigger to its release branch. The
[tagpr configuration template](templates/tagpr-config.template) provides a
starting point for repositories adopting tagpr.

The reusable `release-go.yml` consumes the tag in the same workflow run.
Projects with custom build or attestation steps can call `tagpr.yml` as a
separate job and use its `tag` output.

The bump kind is selected by PR labels:

| Label | Effect |
|-------|--------|
| `tagpr:patch` (default) | v1.1.0 → v1.1.1 |
| `tagpr:minor` | v1.1.0 → v1.2.0 |
| `tagpr:major` | v1.1.0 → v2.0.0 |

A floating major tag (`v1`) is not maintained; consumers pin to a concrete tag
or SHA.

## Adding a new reusable workflow

1. Create `.github/workflows/<name>.yml` with `on: workflow_call`
2. SHA-pin third-party `uses:` (`actions-pin-lint` fails otherwise)
3. Put `cicd-sensor/cicd-sensor-action` first
4. If the caller contract changes, update the affected caller templates and the template revision in public-repo-management
5. Merge the tagpr release PR to cut a tag
