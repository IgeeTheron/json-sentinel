# Design

## Context

See proposal.md for the motivation. Current state:

- **Actions and Node 20:** the 3 workflows use `actions/checkout@v4` and `actions/cache@v4`. `ci.yml` also uses `codecov/codecov-action@v5`, and `docs.yml` uses `actions/upload-pages-artifact@v3` and `actions/deploy-pages@v4`. All are referenced by major-version tag. The last CI run (2026-06-03) printed GitHub's deprecation warning for checkout@v4 and cache@v4. GitHub removed Node 20 from its runners on 2026-09-24.
- **Workflow triggers:** none uses `pull_request_target` or `workflow_run`. No step pushes to git, creates tags, or uploads the workspace, except `docs.yml`, which uploads `doc/api` only.
- **Docs output:** `dart doc --output doc/api` produces no dotfiles. Checked on 2026-12-15 with Dart 3.14.0.
- **Lockfile:** `pubspec.lock` is gitignored, as Dart recommends for library packages. CI resolves fresh each run, and the pub cache key uses `hashFiles('pubspec.yaml')`.
- **SDK constraints:** the package declares `sdk: ">=3.0.0 <4.0.0"`, and CONTRIBUTING.md says "Dart SDK ≥ 3.0.0". `test` 1.34.0 needs `^3.11.0` and `lints` 6.1.0 needs `^3.8.0`, so no SDK below 3.11 can run this repo's checks. Dart 3.11.0 was released on 2026-02-09.
- **Coverage today:** CI runs `dart test --coverage=coverage`, then `dart pub global activate coverage` (unpinned), then `format_coverage --report-on=lib`. Since 1.30, `dart test --coverage-path=<file>` writes LCOV directly, limited by default to the current package.
- **Repo settings:** a `CODECOV_TOKEN` secret exists. The `main` ruleset has no required status checks, so renaming or adding jobs can't block merges. Dependabot alerts and security updates are off.
- **Local tooling:** a local hook blocks running `dart test` directly; tests run through the very_good_cli MCP `test` tool. CI still calls `dart test`.
- **Formatter:** `analysis_options.yaml` sets `formatter: page_width: 150`, and the root lint set enables `require_trailing_commas`. The package's language version follows the SDK floor (3.0 today), and from language 3.7 `dart format` switches to the tall style.
- **Pages environment:** the `github-pages` environment only allows deployments from `main` (custom branch policy). `docs.yml` can't deploy from `ige-70`.
- **Probe results (2026-12-15):** in a scratch copy with `sdk: ^3.11.0` and `test: ^1.34.0`, run on Dart 3.14.0:
  - `dart analyze --fatal-infos` finds no issues, with and without the reformat.
  - All 248 tests pass (very_good_cli `test`, with coverage).
  - `dart doc --dry-run` reports 0 warnings.
  - `dart pub publish --dry-run`'s only warning is about the copy's uncommitted files.
  - Default tall formatting changes 6 files (+119/−417). With `trailing_commas: preserve`, 2 files change (+10/−11): `lib/src/json_sentinel_base.dart` and `example/json_sentinel_example.dart`.

## Goals / Non-Goals

**Goals:**
- Every action is on its latest release, pinned to a commit SHA, and running on Node 24.
- The declared SDK floor is exercised by CI.
- Future drift shows up as Dependabot pull requests.

**Non-Goals:**
- Codecov OIDC and the `pub.dev` environment gate. Separate IGE tickets.
- Turning on Dependabot alerts and security updates, or requiring status checks on `main`. These are repo settings, noted for the hardening tickets.
- Changing `lints`, which is already the latest.
- Anything in `lib/`.
- The machine-level upgrades in IGE-70.

## Decisions

### 1. Jump straight to each action's latest release

- Release notes for each skipped major show nothing this repo depends on:
  - checkout v5 and v6: Node 24, and credentials stored in a separate file.
  - checkout v7: blocks checking out fork PRs under `pull_request_target` and `workflow_run`. We use neither.
  - cache v5 and v6: Node 24 and ESM.
  - codecov v6 and v7: Node 24, and the signing key moved to `codecovsecops`. Inputs are unchanged.
  - upload-pages-artifact v4: dotfiles are left out by default. We produce none.
  - upload-pages-artifact v5 and deploy-pages v5: Node 24.
- *Alternative: one major at a time.* Rejected. It means five or more CI runs to prove the same thing.

### 2. Pin third-party actions to full commit SHAs with a version comment

- Format: `uses: owner/action@<40-char sha> # vX.Y.Z`. This is what GitHub's security hardening guide, OpenSSF Scorecard ("Pinned-Dependencies") and zizmor recommend. A tag can be moved, as in the tj-actions/changed-files compromise of March 2025; a commit SHA can't.
- SHAs resolved on 2026-12-15, dereferencing annotated tags to their commits:
  - actions/checkout `3d3c42e5aac5ba805825da76410c181273ba90b1` (v7.0.1)
  - actions/cache `55cc8345863c7cc4c66a329aec7e433d2d1c52a9` (v6.1.0)
  - codecov/codecov-action `303a32d7a59b442fa8d48b6a1cc6825c09c847a5` (v7.1.1)
  - actions/upload-pages-artifact `fc324d3547104276b827a68afc52ff2a11cc49c9` (v5.0.0)
  - actions/deploy-pages `368f82528645a54fb793d4d04e342629a3f51346` (v5.0.1)
  - dart-lang/setup-dart `2286a0c042b44434fe26d292bbce8d34f7ec662b` (v1.8.2)
- **Exception:** the reusable `dart-lang/setup-dart/.github/workflows/publish.yml@v1` stays on its tag. It's the Dart team's official OIDC publishing workflow, pub.dev ties trust to it, and GitHub's SHA-pinning policy allows reusable workflows to be called by tag.
- Dependabot understands the `# vX.Y.Z` comment and updates the SHA and the comment together.
- *Alternative: major-version tags.* Rejected. They're easier to read, but a re-pointed tag runs unreviewed code in CI.
- *Optional later step:* turn on the repository setting that requires SHA pinning. That's a settings change, so it goes in the hardening tickets.

### 3. Raise the SDK floor to `^3.11.0` and test it in CI

- 3.11.0 is the lowest SDK the repo's own toolchain resolves on (`test` 1.34 needs `^3.11.0`), so it's the lowest floor we can verify. A floor we can't test is a claim, not a guarantee.
- `^3.11.0` is written in caret form to match the dependency style. It means `>=3.11.0 <4.0.0`.
- CI gets a second job, `sdk-floor`, that runs `dart pub get`, `dart analyze --fatal-infos --fatal-warnings` and `dart test` on `sdk: 3.11.0`. The existing `ci` job keeps format, docs, coverage and the publish dry run on `stable`. Those don't need repeating per SDK, and keeping the `ci` job name unchanged keeps the check history.
- *Alternative: a matrix on the existing job.* Rejected. It would duplicate the coverage upload and the publish dry run, and it changes the check name to `ci (stable)`.
- **SemVer.** Below 1.0, Dart reserves the middle number for breaking API changes. Raising the SDK floor breaks no one, because pub resolves older SDKs to 0.4.x, so the next release can be 0.4.1 (or 0.5.0 if it ships new features). The CHANGELOG lists it under `Changed`.

### 4. Keep the trailing-comma convention with `formatter: trailing_commas: preserve`

- Raising the floor to 3.11 moves the package to the tall formatter. By default, tall style adds and removes trailing commas itself, which would reformat 536 lines and fight the project's `require_trailing_commas` convention (CLAUDE.md, Code Style).
- `trailing_commas: preserve` (formatter option, Dart 3.8+) keeps hand-written trailing commas as split points. The reformat drops to about 10 lines in 2 files, and analyze stays clean.
- The reformat lands in the same commit as the SDK change, so `dart format --set-exit-if-changed` stays green in CI.
- *Alternative: accept the default tall style and drop `require_trailing_commas`.* That's a larger, separate style decision. Not done here.
- *Alternative: keep the floor at 3.0 to avoid the reformat.* Rejected. The user chose to raise the floor (see Decision 3).

### 5. Hardening that comes with the bump

- **`persist-credentials: false`** on every `actions/checkout`. No step needs git credentials, and zizmor's `artipacked` audit flags the default.
- **`timeout-minutes`:** 10 on CI, the SDK-floor job and docs; 10 on the publish CI job. This caps runaway jobs. The default limit is 360 minutes.
- **Coverage:** use `dart test --coverage-path=coverage/lcov.info --reporter=github` and drop the `activate coverage` and `format_coverage` steps. The LCOV is limited to the `json_sentinel` package by default, which matches the old `--report-on=lib`. This removes an unpinned global tool. Codecov reads the same file path as before.

### 6. Dependabot follows the Dart team's configuration

- Modelled on `dart-lang/dart_style` and `dart-lang/test`, checked on 2026-12-15.
- **`github-actions`** at `/`: monthly, with every update grouped into one PR.
- **`pub`** at `/`: monthly, with `versioning-strategy: increase-if-necessary`. That's the Dart team's setting for library packages. With no committed lockfile, Dependabot only proposes a change when a new release falls outside the current constraint (for example, a new major version of `test` or `lints`), so in-range releases don't create noise.
- **Cooldown:** set `cooldown: default-days: 7` explicitly on both, as `dart_style` does. Dependabot's built-in default since 2026-07-14 is 3 days. Seven gives more time for a malicious release to be caught, and the delay doesn't matter for dev tooling. Security updates are never delayed.
- **No `labels`:** labels Dependabot can't find make it comment on every PR.
- *Alternative: Renovate.* Rejected. It needs an app install.

### 7. Bump `test` with `dart pub upgrade --major-versions`

- It rewrites the constraint in `pubspec.yaml`. The lockfile is gitignored, so there's nothing else to commit.

### 8. CHANGELOG: two `Changed` bullets under `[Unreleased]`

- One for consumers: "Minimum Dart SDK raised to 3.11.0."
- One for contributors: "CI actions upgraded to Node 24 releases and pinned to commit SHAs; the `test` dev dependency bumped to ^1.34.0; CI now also tests the minimum SDK; Dependabot added."
- The formatter setting and the small reformat aren't visible to consumers, so they don't get a bullet.
- Keep a Changelog has no `Chore` heading, and CLAUDE.md allows only the six standard headings.

## Risks / Trade-offs

- [A new action release behaves differently on hosted runners] → The PR's CI run exercises checkout, cache, setup-dart and codecov. Revert only the failing action.
- [`docs.yml` can't deploy from `ige-70`, because the `github-pages` environment allows `main` only] → Before merge, check the docs build locally (`dart doc --output` into a scratch folder, with no dotfiles). After merge, the push to `main` runs `docs.yml`; confirm the deployment then. Don't loosen the environment's branch policy just to test. The publish CI job mirrors `ci.yml`.
- [Codecov v7 rejects the token or the signature check fails] → The PR run is the evidence. Roll back to the v5 SHA.
- [`--coverage-path` produces different LCOV paths and Codecov shows 0% or a drop] → Compare the PR's Codecov report with `main`'s. Fall back to the old `format_coverage` steps, with `coverage` pinned to a version.
- [Code relies on something newer than 3.11, or analyzer 14.7 flags new lints] → The `sdk-floor` job and the local analyze catch it. Fix the code. If a fix touches the public API, stop and revisit the plan.
- [The tall formatter in a future SDK changes formatting again] → `dart format --set-exit-if-changed` in CI catches it, and formatting follows the package's language version, not the installed SDK.
- [Dependabot's pub support doesn't cope well with a repo that has no lockfile] → `dart-lang/dart_style` runs this same setup. If the first run errors, the Dependabot tab shows it; fall back to `github-actions` only.
- [Consumers on Dart <3.11 stop getting updates] → Expected. 3.11 is 10 months old, and Flutter stable bundles 3.14. Recorded in the CHANGELOG.
- [A pinned SHA misses a security release of an action] → Dependabot security updates aren't delayed by the cooldown. Turning on Dependabot alerts is in the hardening ticket.

## Migration Plan

1. Make the changes on `ige-70`, run every local gate, then push and open a PR that links IGE-70.
2. Merge once both CI jobs are green.
3. On `main`, confirm the `docs.yml` deployment and the Codecov upload.
4. The next json_sentinel release can be 0.4.1; the SDK floor alone doesn't need a minor bump (see Decision 3).
5. Rollback: revert the merge commit. No data or persisted state changes.
