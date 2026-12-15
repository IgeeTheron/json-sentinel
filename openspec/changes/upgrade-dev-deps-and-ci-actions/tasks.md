# Tasks

## 1. SDK floor and dev dependencies

- [x] 1.1 Change `environment.sdk` in `pubspec.yaml` to `^3.11.0`, and CONTRIBUTING.md's prerequisite to "Dart SDK ≥ 3.11.0". Verify with `grep -n "sdk:" pubspec.yaml` and `grep -n "3.11" CONTRIBUTING.md`.
- [x] 1.2 Run `dart pub upgrade --major-versions`. Confirm `pubspec.yaml` has `test: ^1.34.0` and `lints: ^6.1.0` unchanged, and that `dart pub outdated` shows no outdated direct dev dependencies. `pubspec.lock` stays untracked (`git status` doesn't list it).
- [x] 1.3 In `analysis_options.yaml`, add `trailing_commas: preserve` under the existing `formatter:` block (design.md, Decision 4). Run `dart format .` and confirm that only `lib/src/json_sentinel_base.dart` and `example/json_sentinel_example.dart` change, by about 10 lines, and that `dart format --set-exit-if-changed .` then exits 0. If many more files change, stop and revisit Decision 4.
- [x] 1.4 Run `dart analyze --fatal-infos --fatal-warnings`, and run the tests with the very_good_cli MCP `test` tool (a local hook blocks `dart test`). Confirm analyze finds no issues and all 248 tests pass. If a fix would touch the public API, stop and revisit the plan.
- [x] 1.5 Update `CLAUDE.md`, Code Style section: next to the 150-character line-length note, say that the formatter preserves trailing commas (`formatter: trailing_commas: preserve`) and that the minimum SDK is 3.11. Check with grep that both lines are present.

## 2. GitHub Actions: bump, pin and harden

- [x] 2.1 In all 3 workflows, replace `actions/checkout@v4`, `actions/cache@v4` and `dart-lang/setup-dart@v1` with the SHA-pinned versions from design.md Decision 2, each with its `# vX.Y.Z` comment. Add `persist-credentials: false` to every checkout. Verify that `grep -rnE "uses: [^ ]+@v[0-9]+\s*$" .github/workflows` matches only `dart-lang/setup-dart/.github/workflows/publish.yml@v1`.
- [x] 2.2 In `ci.yml`, replace the `dart test --coverage=coverage` step and the "Activate coverage" and "Format coverage to lcov" steps with one step: `dart test --coverage-path=coverage/lcov.info --reporter=github`. Pin `codecov/codecov-action` to the v7.1.1 SHA, keeping its `token` and `files: coverage/lcov.info` inputs. Verify that no `pub global activate coverage` remains.
- [x] 2.3 In `ci.yml`, add an `sdk-floor` job on `ubuntu-latest` (`timeout-minutes: 10`, `contents: read`). It checks out (pinned, `persist-credentials: false`), sets up Dart `sdk: 3.11.0` (pinned), runs `dart pub get`, then `dart analyze --fatal-infos --fatal-warnings`, then `dart test`. Verify by YAML-parsing the file and checking both jobs exist.
- [x] 2.4 In `docs.yml`, pin `actions/upload-pages-artifact` to the v5.0.0 SHA and `actions/deploy-pages` to the v5.0.1 SHA, with no `include-hidden-files`. Verify with grep.
- [x] 2.5 Add `timeout-minutes: 10` to the `ci` job in `ci.yml`, the `deploy` job in `docs.yml`, and the `ci` job in `publish.yml`. Leave the reusable `publish` job alone, since `timeout-minutes` isn't allowed on a job that calls a reusable workflow. Verify that all 3 files parse as YAML: `python3 -c 'import yaml,sys;[yaml.safe_load(open(f)) for f in sys.argv[1:]]' .github/workflows/*.yml` exits 0.
- [x] 2.6 Update `CLAUDE.md`'s CI section: the `ci.yml` entry mentions the new `sdk-floor` job (analyze and test on Dart 3.11.0) and that coverage comes from `dart test --coverage-path`. Check by reading the section.
- [x] 2.7 Check each pinned SHA against its tag: for each action, `gh api repos/<owner>/<action>/commits/<sha> -q .sha` returns the same SHA. Also check that `git ls-remote https://github.com/<owner>/<action> refs/tags/<tag>^{}` points at it, or at the tag object for lightweight tags.

## 3. Dependabot

- [x] 3.1 Create `.github/dependabot.yml` (version 2) with two ecosystems (design.md, Decision 6). `github-actions` at `/`: monthly, `cooldown: default-days: 7`, all updates grouped into one PR. `pub` at `/`: monthly, `cooldown: default-days: 7`, `versioning-strategy: increase-if-necessary`. No `labels`. Verify it parses as YAML and lists both ecosystems with those keys.

## 4. Changelog

- [x] 4.1 Under `## [Unreleased]` in `CHANGELOG.md`, add `### Changed` with two bullets: "Minimum Dart SDK raised to 3.11.0", and "CI actions upgraded to Node 24 releases and pinned to commit SHAs; the `test` dev dependency bumped to ^1.34.0; CI now also tests the minimum SDK; Dependabot added". Verify that `git diff CHANGELOG.md` shows additions only, under `[Unreleased]`.

## 5. Integration checks

- [x] 5.1 Run every local gate and confirm each exits 0: `dart format --set-exit-if-changed .`, `dart analyze --fatal-infos --fatal-warnings`, the tests (very_good_cli MCP `test` tool), `dart doc --dry-run`, `bash scripts/test_scripts.sh`, `bash scripts/publish.sh --dry-run`.
- [ ] 5.2 After you approve pushing, push `ige-70` and open the PR. Confirm in its checks that the `ci` job (cache restore, the `--coverage-path` test step, the Codecov upload, the publish dry run) and the `sdk-floor` job both pass (`gh pr checks`). Confirm the Codecov PR comment shows coverage similar to `main`.
- [x] 5.3 Pre-merge docs check: run `dart doc --output <scratch dir>` locally and confirm it exits 0 and the output has no dotfiles (`find <dir> -name '.*'` prints nothing), so upload-pages-artifact v5 won't drop anything. The real Pages deployment can only run from `main` (environment branch policy) and is checked in the follow-up below.

## Workflow follow-up

- After merge, confirm that `docs.yml` deployed (`gh run list -w "Deploy docs" -L 1`, then open the docs site), and that the Codecov upload on `main` succeeded. Then archive this change.
- Tick section 7 of IGE-70 in Linear.
- The next json_sentinel release is a minor version bump because of the SDK floor (handled by the release tickets, not this change).
