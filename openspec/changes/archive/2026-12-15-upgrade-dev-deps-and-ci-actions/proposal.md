# Proposal

## Why

GitHub removed Node 20 from its runners on 2026-09-24. Every action json_sentinel's CI pins (checkout@v4, cache@v4 and others) was built for Node 20. The last CI run, on 2026-06-03, already warned about this. The workflows also reference third-party actions by version tags that their owners can move, the `test` dev dependency is three minor versions behind, and nothing stops this drift from happening again. Separately, the package claims Dart SDK `>=3.0.0` but never tests that floor. The dev toolchain can't even resolve below 3.11. The 1.0.0 release (IGE-22) should ship on supported, verified tooling with an SDK floor that's actually tested. Tracked as Linear IGE-70, section 7. The machine-level upgrades in the rest of IGE-70 are out of scope here.

## What Changes

- **SDK floor:** raise `environment.sdk` from `>=3.0.0 <4.0.0` to `^3.11.0`. Consumers on Dart 3.0–3.10 keep resolving json_sentinel 0.4.x. Also update CONTRIBUTING.md's "Dart SDK ≥ 3.0.0" to match.
- **Formatter:** the higher floor raises the package's language version from 3.0 to 3.11, and from 3.7 `dart format` uses the new "tall" style. Add `formatter: trailing_commas: preserve` to `analysis_options.yaml` so the existing trailing-comma convention stays, then reformat. Measured on a copy: 2 files and about 10 lines change, compared with 6 files and 536 lines with the default tall style.
- **SDK floor test:** add a CI job that runs analyze and the tests on Dart 3.11.0, alongside the existing job on `stable`.
- **Dev dependencies:** bump `test` from `^1.31.1` to `^1.34.0`. `lints` 6.1.0 is already the latest. `pubspec.lock` is gitignored, so this is a `pubspec.yaml`-only change.
- **GitHub Actions**, all on Node 24 and all pinned to a full commit SHA with a version comment:
  - `actions/checkout` v4 → v7.0.1
  - `actions/cache` v4 → v6.1.0
  - `codecov/codecov-action` v5 → v7.1.1
  - `actions/upload-pages-artifact` v3 → v5.0.0
  - `actions/deploy-pages` v4 → v5.0.1
  - `dart-lang/setup-dart` v1 → v1.8.2 (pinned to its SHA)
  - The Dart team's reusable `dart-lang/setup-dart/.github/workflows/publish.yml@v1` stays on its tag.
- **Workflow hardening that comes with the bump:**
  - `persist-credentials: false` on every checkout (no step pushes to git).
  - `timeout-minutes` on every job.
  - Coverage comes from `dart test --coverage-path` (available since test 1.30) instead of globally activating an unpinned `coverage` tool and running `format_coverage`.
- **Dependabot:** add `.github/dependabot.yml` to keep GitHub Actions (including the SHA pins) and pub dev dependencies up to date. Its settings follow the Dart team's own repos: a 7-day cooldown, and `increase-if-necessary` for pub.
- **Contributor docs:** update `CLAUDE.md` (Code Style and CI sections) and `CONTRIBUTING.md` for the new SDK floor, the formatter setting and the `sdk-floor` job.
- **CHANGELOG:** add entries under `[Unreleased]`.
- No change to the public API, runtime behaviour or `lib/`. The package still has zero runtime dependencies.

## Capabilities

### New Capabilities

None. This change covers tooling and platform constraints only.

### Modified Capabilities

None. No behaviour a spec would describe changes, so the change sets `skip_specs: true`. The SDK floor is a compatibility constraint, not a behaviour.

## Impact

- **Files:** `pubspec.yaml`, `analysis_options.yaml`, `CLAUDE.md`, `CONTRIBUTING.md`, `lib/src/json_sentinel_base.dart` and `example/json_sentinel_example.dart` (formatting only), `.github/workflows/ci.yml`, `.github/workflows/docs.yml`, `.github/workflows/publish.yml`, the new `.github/dependabot.yml`, and `CHANGELOG.md`.
- **Consumers:** the next release needs Dart 3.11 or newer (released 2026-02-09; current stable is 3.14). Pub resolves users on older SDKs to 0.4.x automatically, so nothing breaks for them; they just won't get new releases. Dev dependencies aren't part of the published package's dependency graph.
- **CI:** one extra job, for the SDK floor. The docs deployment and the Codecov upload only run on `main` or with the token, so they're checked after merge as well as in the PR run.
- **Publishing:** the tag-triggered `publish.yml` is changed but can't be exercised without a release. Its CI job runs format, analyze and `dart test` on stable. It doesn't run the SDK-floor job, the script tests, the docs build, coverage or the publish dry run, so a release tag relies on `ci.yml` having passed on `main`.
- **Out of scope, tracked as separate IGE tickets:** Codecov OIDC authentication, and a `pub.dev` GitHub environment gate for publishing.
