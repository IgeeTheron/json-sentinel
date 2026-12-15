#!/usr/bin/env bash
# shellcheck shell=bash
#
# test_scripts.sh — Test suite for json_sentinel shell scripts
#
# Tests lib.sh, publish.sh and the git hooks in .githooks/ without executing
# real pub operations.
# Run from the package root: bash scripts/test_scripts.sh
#

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0

ok()   { echo "  ✅ $*"; PASS=$((PASS + 1)); }
fail() { echo "  ❌ $*"; FAIL=$((FAIL + 1)); }

run_test() {
  local desc="$1"; shift
  if "$@" >/dev/null 2>&1; then
    ok "$desc"
  else
    fail "$desc"
  fi
}

run_test_fails() {
  local desc="$1"; shift
  if ! "$@" >/dev/null 2>&1; then
    ok "$desc"
  else
    fail "$desc"
  fi
}

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "🧪 json_sentinel script tests"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

########################################
# lib.sh
########################################

echo ""
echo "▶ lib.sh"

run_test_fails "direct execution is blocked" \
  bash "$ROOT/scripts/lib.sh"

run_test "hr() prints a separator line" \
  bash -c "
    die() { exit 1; }
    DRY_RUN=false
    source '$ROOT/scripts/lib.sh'
    output=\$(hr)
    echo \"\$output\" | grep -q '━'
  "

run_test "require_cmd passes for an available command" \
  bash -c "
    die() { exit 1; }
    DRY_RUN=false
    source '$ROOT/scripts/lib.sh'
    require_cmd echo
  "

run_test_fails "require_cmd fails for a non-existent command" \
  bash -c "
    die() { exit 1; }
    DRY_RUN=false
    source '$ROOT/scripts/lib.sh'
    require_cmd __command_that_does_not_exist__
  "

run_test "run_pretty in DRY_RUN=true prints command without executing" \
  bash -c "
    die() { exit 1; }
    DRY_RUN=true
    source '$ROOT/scripts/lib.sh'
    # Use a command that would fail if actually executed — proving it was not run
    output=\$(run_pretty 'test title' __command_that_does_not_exist__ --flag)
    echo \"\$output\" | grep -q '__command_that_does_not_exist__'
  "

run_test "run_pretty DRY_RUN=true formats flags on continuation lines" \
  bash -c "
    die() { exit 1; }
    DRY_RUN=true
    source '$ROOT/scripts/lib.sh'
    output=\$(run_pretty 'test' some_cmd --flag-a --flag-b)
    echo \"\$output\" | grep -q '\-\-flag-a'
    echo \"\$output\" | grep -q '\-\-flag-b'
  "

run_test "run_pretty DRY_RUN=true with no flags prints command on one line" \
  bash -c "
    die() { exit 1; }
    DRY_RUN=true
    source '$ROOT/scripts/lib.sh'
    output=\$(run_pretty 'test' some_cmd)
    echo \"\$output\" | grep -q 'some_cmd'
    ! echo \"\$output\" | grep -q '\\\\'
  "

run_test "run_pretty DRY_RUN=false executes command and prefixes output" \
  bash -c "
    die() { exit 1; }
    DRY_RUN=false
    source '$ROOT/scripts/lib.sh'
    output=\$(run_pretty 'test' echo hello 2>&1)
    echo \"\$output\" | grep -q '│ hello'
  "

run_test_fails "run_pretty DRY_RUN=false calls die() when command fails" \
  bash -c "
    die() { exit 1; }
    DRY_RUN=false
    source '$ROOT/scripts/lib.sh'
    run_pretty 'test' bash -c 'exit 1'
  "

########################################
# publish.sh — help
########################################

echo ""
echo "▶ publish.sh --help"

run_test "--help exits 0" \
  bash "$ROOT/scripts/publish.sh" --help

run_test "--help output contains 'USAGE'" \
  bash -c "bash '$ROOT/scripts/publish.sh' --help | grep -q 'USAGE'"

run_test "--help output contains '--dry-run'" \
  bash -c "bash '$ROOT/scripts/publish.sh' --help | grep -q '\-\-dry-run'"

run_test "--help output contains '--force'" \
  bash -c "bash '$ROOT/scripts/publish.sh' --help | grep -q '\-\-force'"

run_test "--help output contains 'EXAMPLES'" \
  bash -c "bash '$ROOT/scripts/publish.sh' --help | grep -q 'EXAMPLES'"

########################################
# publish.sh — argument validation
########################################

echo ""
echo "▶ publish.sh — argument validation"

run_test_fails "unknown argument exits non-zero" \
  bash "$ROOT/scripts/publish.sh" --unknown-flag

run_test "recognises --dry-run without error" \
  bash -c "
    tmp=\$(mktemp -d)
    output=\$(cd \"\$tmp\" && bash '$ROOT/scripts/publish.sh' --dry-run 2>&1 || true)
    rm -rf \"\$tmp\"
    ! echo \"\$output\" | grep -q 'Unknown argument'
  "

run_test "recognises --force without error" \
  bash -c "
    tmp=\$(mktemp -d)
    output=\$(cd \"\$tmp\" && bash '$ROOT/scripts/publish.sh' --force 2>&1 || true)
    rm -rf \"\$tmp\"
    ! echo \"\$output\" | grep -q 'Unknown argument'
  "

########################################
# publish.sh — version validation
########################################

echo ""
echo "▶ publish.sh — version validation"

run_test "accepts MAJOR.MINOR.PATCH version" \
  bash -c "
    tmp=\$(mktemp -d)
    printf 'name: json_sentinel\nversion: 1.0.0\n' > \"\$tmp/pubspec.yaml\"
    output=\$(cd \"\$tmp\" && bash '$ROOT/scripts/publish.sh' --dry-run 2>&1 || true)
    rm -rf \"\$tmp\"
    ! echo \"\$output\" | grep -q 'not publishable'
  "

run_test "accepts MAJOR.MINOR.PATCH+BUILD version" \
  bash -c "
    tmp=\$(mktemp -d)
    printf 'name: json_sentinel\nversion: 0.1.0+1\n' > \"\$tmp/pubspec.yaml\"
    output=\$(cd \"\$tmp\" && bash '$ROOT/scripts/publish.sh' --dry-run 2>&1 || true)
    rm -rf \"\$tmp\"
    ! echo \"\$output\" | grep -q 'not publishable'
  "

run_test_fails "rejects pre-release version (1.0.0-beta)" \
  bash -c "
    tmp=\$(mktemp -d)
    printf 'name: json_sentinel\nversion: 1.0.0-beta\n' > \"\$tmp/pubspec.yaml\"
    result=0
    (cd \"\$tmp\" && bash '$ROOT/scripts/publish.sh' --dry-run 2>&1) || result=\$?
    rm -rf \"\$tmp\"
    exit \$result
  "

run_test_fails "rejects pre-release version (0.1.0-dev)" \
  bash -c "
    tmp=\$(mktemp -d)
    printf 'name: json_sentinel\nversion: 0.1.0-dev\n' > \"\$tmp/pubspec.yaml\"
    result=0
    (cd \"\$tmp\" && bash '$ROOT/scripts/publish.sh' --dry-run 2>&1) || result=\$?
    rm -rf \"\$tmp\"
    exit \$result
  "

run_test_fails "fails when pubspec.yaml is missing" \
  bash -c "
    tmp=\$(mktemp -d)
    result=0
    (cd \"\$tmp\" && bash '$ROOT/scripts/publish.sh' --dry-run 2>&1) || result=\$?
    rm -rf \"\$tmp\"
    exit \$result
  "

run_test_fails "fails when version line is missing from pubspec.yaml" \
  bash -c "
    tmp=\$(mktemp -d)
    printf 'name: json_sentinel\n' > \"\$tmp/pubspec.yaml\"
    result=0
    (cd \"\$tmp\" && bash '$ROOT/scripts/publish.sh' --dry-run 2>&1) || result=\$?
    rm -rf \"\$tmp\"
    exit \$result
  "

run_test "prints package version from pubspec.yaml" \
  bash -c "
    tmp=\$(mktemp -d)
    printf 'name: json_sentinel\nversion: 2.3.4\n' > \"\$tmp/pubspec.yaml\"
    output=\$(cd \"\$tmp\" && bash '$ROOT/scripts/publish.sh' --dry-run 2>&1 || true)
    rm -rf \"\$tmp\"
    echo \"\$output\" | grep -q '2.3.4'
  "

########################################
# publish.sh — dry-run (real package)
########################################

echo ""
echo "▶ publish.sh --dry-run (against real package)"

run_test "--dry-run exits 0 from package root" \
  bash -c "cd '$ROOT' && bash scripts/publish.sh --dry-run"

run_test "--dry-run output confirms dry-run complete" \
  bash -c "cd '$ROOT' && bash scripts/publish.sh --dry-run 2>&1 | grep -q 'Dry-run complete'"

run_test "--dry-run actually invokes dart pub publish" \
  bash -c "cd '$ROOT' && bash scripts/publish.sh --dry-run 2>&1 | grep -q 'Publishing json_sentinel'"

########################################
# .githooks — commit-msg, pre-commit, pre-push
########################################

# Every hook runs in a scratch directory outside any repository, with global
# and system git config ignored, so only the GIT_CONFIG_* variables each case
# passes count. A fake `dart` on PATH stands in for the toolchain. It exits 9
# if git's hook variables leak through to it.
HOOK_TMP=$(mktemp -d)
trap 'rm -rf "$HOOK_TMP"' EXIT
mkdir -p "$HOOK_TMP/bin" "$HOOK_TMP/repo/scripts"
cat >"$HOOK_TMP/bin/dart" <<'FAKE'
#!/usr/bin/env bash
if [[ -n "${GIT_DIR:-}${GIT_WORK_TREE:-}${GIT_INDEX_FILE:-}${GIT_COMMON_DIR:-}" ]]; then
  echo "GIT ENV LEAKED"
  exit 9
fi
case "${1:-}" in
  format)  exit "${FAKE_FORMAT_EXIT:-0}" ;;
  analyze) exit "${FAKE_ANALYZE_EXIT:-0}" ;;
  test)
    if [[ -n "${FAKE_TEST_SLEEP:-}" ]]; then
      # Signal the hook from inside the job, as early as the job can run.
      if [[ -n "${FAKE_TEST_SIGNAL_PARENT:-}" ]]; then
        sleep "$FAKE_TEST_SLEEP" >/dev/null 2>&1 &
        echo $! >"$FAKE_SLEEP_PID_FILE"
        kill -TERM "$PPID"
        wait $!
        exit 0
      fi
      # A child process, so the timeout test can check that it was killed too.
      # Its output goes to /dev/null: a survivor holding the test's output pipe
      # open would make the test wait for it to exit, hiding the leak.
      sleep "$FAKE_TEST_SLEEP" >/dev/null 2>&1 &
      sleep_pid=$!
      # Record the hook's timeout watcher: the hook's other child, which is
      # its own process group leader. Done before writing the sleep PID,
      # because the test signals the hook as soon as that file appears.
      if [[ -n "${FAKE_WATCHER_PGID_FILE:-}" ]]; then
        for _ in $(seq 50); do
          for pid in $(pgrep -P "$PPID"); do
            if [[ $pid != "$$" ]]; then
              ps -o pgid= -p "$pid" | tr -d ' ' >"$FAKE_WATCHER_PGID_FILE"
              break 2
            fi
          done
          sleep 0.1
        done
      fi
      echo "$sleep_pid" >"$FAKE_SLEEP_PID_FILE"
      wait "$sleep_pid"
    fi
    exit "${FAKE_TEST_EXIT:-0}" ;;
esac
FAKE
# pre-push calls scripts/test_scripts.sh. This stub stops it from calling this suite again.
# shellcheck disable=SC2016 # expands when the stub runs, not here
echo 'exit "${FAKE_SCRIPTS_EXIT:-0}"' >"$HOOK_TMP/repo/scripts/test_scripts.sh"
chmod +x "$HOOK_TMP/bin/dart"

FAKE_PATH="$HOOK_TMP/bin:$PATH"
# A PATH with bash and git but no dart. /usr/bin won't do: Debian's dart
# package installs /usr/bin/dart.
mkdir -p "$HOOK_TMP/nodart"
ln -s "$(command -v bash)" "$HOOK_TMP/nodart/bash"
ln -s "$(command -v git)" "$HOOK_TMP/nodart/git"
NO_DART_PATH="$HOOK_TMP/nodart"
MSG="$HOOK_TMP/msg"
SIGN_OK=(GIT_CONFIG_COUNT=4
  GIT_CONFIG_KEY_0=commit.gpgsign GIT_CONFIG_VALUE_0=true
  GIT_CONFIG_KEY_1=user.signingkey GIT_CONFIG_VALUE_1=FAKEKEY
  GIT_CONFIG_KEY_2=gpg.format GIT_CONFIG_VALUE_2=openpgp
  GIT_CONFIG_KEY_3=gpg.program GIT_CONFIG_VALUE_3=true)
LEAKED_GIT_ENV=(GIT_DIR="$ROOT/.git" GIT_WORK_TREE="$ROOT" GIT_INDEX_FILE="$ROOT/.git/index" GIT_COMMON_DIR="$ROOT/.git")

# hook_expect <description> <pass|fail> <output regex, or ''> <env assignments...> <command...>
hook_expect() {
  local desc=$1 want=$2 pattern=$3
  shift 3
  local out status=0
  out=$(cd "$HOOK_TMP/repo" && env GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 "$@" 2>&1) || status=$?
  if [[ $want == pass && $status -ne 0 ]] || [[ $want == fail && $status -eq 0 ]]; then
    fail "$desc (exit $status): ${out:0:200}"
  elif [[ -n $pattern ]] && ! grep -qE -- "$pattern" <<<"$out"; then
    fail "$desc (output lacks '$pattern'): ${out:0:200}"
  else
    ok "$desc"
  fi
}

echo ""
echo "▶ .githooks/commit-msg"

commit_msg() {
  local desc=$1 want=$2 pattern=$3
  shift 3
  printf '%s\n' "$@" >"$MSG"
  hook_expect "$desc" "$want" "$pattern" bash "$ROOT/.githooks/commit-msg" "$MSG"
}

commit_msg "accepts a plain conventional subject" pass '' "feat: add strict mode"
commit_msg "accepts a ticket as the scope" pass '' "ci(IGE-70): pin actions to commit SHAs"
commit_msg "accepts a breaking-change marker" pass '' "feat!: drop Dart 3.10"
commit_msg "accepts a --fixup subject" pass '' "fixup! ci(IGE-70): pin actions"
commit_msg "accepts git's merge subject" pass '' "Merge branch 'main' into ige-70"
commit_msg "rejects a trailer with a space before the colon" fail 'Co-authored-by trailer' \
  "feat: add strict mode" "" "Co-authored-by : Someone <someone@example.com>"

# commit_msg_env <description> <pass|fail> <regex> <env assignment> <message lines...>
commit_msg_env() {
  local desc=$1 want=$2 pattern=$3 env_var=$4
  shift 4
  printf '%s\n' "$@" >"$MSG"
  hook_expect "$desc" "$want" "$pattern" "$env_var" bash "$ROOT/.githooks/commit-msg" "$MSG"
}
# Git runs hooks with GIT_EDITOR=: when no editor was used (-m, -F).
commit_msg_env "editor: reads the subject after comments and blank lines" pass '' GIT_EDITOR=vi \
  "# Please enter the commit message" "" "docs: explain hooks"
commit_msg_env "editor: rejects a commented-out conventional subject" fail 'Conventional Commits' GIT_EDITOR=vi \
  "# docs: explain hooks" "IGE-70: explain hooks"
commit_msg_env "-m: checks a # line, which git keeps, as the subject" fail 'Got:      # heading' GIT_EDITOR=: \
  "# heading" "" "feat: add thing"
printf '%s\n' "# heading" "" "feat: add thing" >"$MSG"
hook_expect "commit.cleanup=scissors keeps # lines, so checks them as the subject" fail 'Got:      # heading' \
  GIT_EDITOR=vi GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=commit.cleanup GIT_CONFIG_VALUE_0=scissors \
  bash "$ROOT/.githooks/commit-msg" "$MSG"
hook_expect "commit.cleanup=strip drops # lines even without an editor" pass '' \
  GIT_EDITOR=: GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=commit.cleanup GIT_CONFIG_VALUE_0=strip \
  bash "$ROOT/.githooks/commit-msg" "$MSG"
commit_msg "accepts the trailer named mid-line in the body" pass '' "docs: explain hooks" "" "Never add a Co-authored-by: line."
commit_msg "rejects a ticket-prefixed subject" fail 'Conventional Commits' "IGE-70: upgrade CI actions"
commit_msg "rejects a revert subject" fail 'Conventional Commits' 'Revert "feat: add strict mode"'
commit_msg "rejects an unknown type" fail 'Conventional Commits' "feature: add strict mode"
commit_msg "rejects a Co-authored-by trailer" fail 'Co-authored-by trailer' \
  "feat: add strict mode" "" "Co-authored-by: Someone <someone@example.com>"
commit_msg "rejects the trailer in any casing" fail 'CO-AUTHORED-BY' \
  "feat: add strict mode" "" "CO-AUTHORED-BY: Someone <someone@example.com>"

echo ""
echo "▶ .githooks/pre-commit"

PRE_COMMIT="$ROOT/.githooks/pre-commit"

hook_expect "blocks when commit.gpgsign is off" fail 'commit.gpgsign is not enabled' \
  GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=commit.gpgsign GIT_CONFIG_VALUE_0=false PATH="$FAKE_PATH" bash "$PRE_COMMIT"
hook_expect "blocks SSH signing with no key and no defaultKeyCommand" fail 'neither user.signingkey' \
  GIT_CONFIG_COUNT=2 GIT_CONFIG_KEY_0=commit.gpgsign GIT_CONFIG_VALUE_0=true GIT_CONFIG_KEY_1=gpg.format \
  GIT_CONFIG_VALUE_1=ssh PATH="$FAKE_PATH" bash "$PRE_COMMIT"
hook_expect "accepts SSH signing through gpg.ssh.defaultKeyCommand" pass '' \
  GIT_CONFIG_COUNT=4 GIT_CONFIG_KEY_0=commit.gpgsign GIT_CONFIG_VALUE_0=true GIT_CONFIG_KEY_1=gpg.format \
  GIT_CONFIG_VALUE_1=ssh GIT_CONFIG_KEY_2=gpg.ssh.defaultKeyCommand GIT_CONFIG_VALUE_2="ssh-add -L" \
  GIT_CONFIG_KEY_3=gpg.ssh.program GIT_CONFIG_VALUE_3=true \
  PATH="$FAKE_PATH" bash "$PRE_COMMIT"
hook_expect "accepts OpenPGP signing without user.signingkey" pass '' \
  GIT_CONFIG_COUNT=2 GIT_CONFIG_KEY_0=commit.gpgsign GIT_CONFIG_VALUE_0=true GIT_CONFIG_KEY_1=gpg.program \
  GIT_CONFIG_VALUE_1=true PATH="$FAKE_PATH" bash "$PRE_COMMIT"
hook_expect "accepts commit.gpgsign=yes" pass '' \
  "${SIGN_OK[@]}" GIT_CONFIG_VALUE_0=yes PATH="$FAKE_PATH" bash "$PRE_COMMIT"
hook_expect "blocks when the SSH signing program is missing" fail "/nonexistent/ssh-keygen' \(gpg.format=ssh\)" \
  "${SIGN_OK[@]}" GIT_CONFIG_VALUE_2=ssh GIT_CONFIG_KEY_3=gpg.ssh.program GIT_CONFIG_VALUE_3=/nonexistent/ssh-keygen \
  PATH="$FAKE_PATH" bash "$PRE_COMMIT"
hook_expect "x509 uses gpg.x509.program, not gpg.program" fail "/nonexistent/gpgsm' \(gpg.format=x509\)" \
  GIT_CONFIG_COUNT=5 GIT_CONFIG_KEY_0=commit.gpgsign GIT_CONFIG_VALUE_0=true GIT_CONFIG_KEY_1=user.signingkey \
  GIT_CONFIG_VALUE_1=FAKEKEY GIT_CONFIG_KEY_2=gpg.format GIT_CONFIG_VALUE_2=x509 GIT_CONFIG_KEY_3=gpg.program \
  GIT_CONFIG_VALUE_3=true GIT_CONFIG_KEY_4=gpg.x509.program GIT_CONFIG_VALUE_4=/nonexistent/gpgsm \
  PATH="$FAKE_PATH" bash "$PRE_COMMIT"
# Git uses whichever OpenPGP program alias comes last in config order.
hook_expect "uses the later alias: gpg.program after gpg.openpgp.program" pass '' \
  GIT_CONFIG_COUNT=4 GIT_CONFIG_KEY_0=commit.gpgsign GIT_CONFIG_VALUE_0=true \
  GIT_CONFIG_KEY_1=gpg.openpgp.program GIT_CONFIG_VALUE_1=/nonexistent/old-gpg \
  GIT_CONFIG_KEY_2=gpg.program GIT_CONFIG_VALUE_2=true GIT_CONFIG_KEY_3=user.signingkey GIT_CONFIG_VALUE_3=FAKEKEY \
  PATH="$FAKE_PATH" bash "$PRE_COMMIT"
hook_expect "uses the later alias: gpg.openpgp.program after gpg.program" fail "/nonexistent/new-gpg' \(gpg.format=openpgp\)" \
  GIT_CONFIG_COUNT=3 GIT_CONFIG_KEY_0=commit.gpgsign GIT_CONFIG_VALUE_0=true \
  GIT_CONFIG_KEY_1=gpg.program GIT_CONFIG_VALUE_1=true \
  GIT_CONFIG_KEY_2=gpg.openpgp.program GIT_CONFIG_VALUE_2=/nonexistent/new-gpg \
  PATH="$FAKE_PATH" bash "$PRE_COMMIT"
hook_expect "blocks when dart is not on PATH" fail "'dart' is not on PATH" \
  "${SIGN_OK[@]}" PATH="$NO_DART_PATH" bash "$PRE_COMMIT"
hook_expect "blocks on a dart format failure" fail 'dart format found' \
  "${SIGN_OK[@]}" FAKE_FORMAT_EXIT=1 PATH="$FAKE_PATH" bash "$PRE_COMMIT"
hook_expect "blocks on a dart analyze failure" fail 'dart analyze found' \
  "${SIGN_OK[@]}" FAKE_ANALYZE_EXIT=1 PATH="$FAKE_PATH" bash "$PRE_COMMIT"
hook_expect "passes when signing, format and analyze are clean" pass 'pre-commit checks passed' \
  "${SIGN_OK[@]}" PATH="$FAKE_PATH" bash "$PRE_COMMIT"
hook_expect "unsets git's hook variables before running dart" pass 'pre-commit checks passed' \
  "${SIGN_OK[@]}" "${LEAKED_GIT_ENV[@]}" PATH="$FAKE_PATH" bash "$PRE_COMMIT"

echo ""
echo "▶ .githooks/pre-push"

PRE_PUSH="$ROOT/.githooks/pre-push"

hook_expect "blocks when dart is not on PATH" fail "'dart' is not on PATH" PATH="$NO_DART_PATH" bash "$PRE_PUSH"
hook_expect "blocks on a script test failure" fail 'test_scripts.sh found failures' \
  FAKE_SCRIPTS_EXIT=1 PATH="$FAKE_PATH" bash "$PRE_PUSH"
hook_expect "blocks on a dart test failure" fail 'dart test failed' FAKE_TEST_EXIT=1 PATH="$FAKE_PATH" bash "$PRE_PUSH"
hook_expect "stops a hung test run at the timeout" fail 'stopped after 1s' \
  PRE_PUSH_TIMEOUT=1 FAKE_TEST_SLEEP=60 FAKE_SLEEP_PID_FILE="$HOOK_TMP/sleep.pid" PATH="$FAKE_PATH" bash "$PRE_PUSH"
sleep_pid=$(cat "$HOOK_TMP/sleep.pid" 2>/dev/null || true)
if [[ -z $sleep_pid ]]; then
  fail "timeout kills the test run's child processes (the fake test never started)"
elif kill -0 "$sleep_pid" 2>/dev/null; then
  kill "$sleep_pid"
  fail "timeout kills the test run's child processes (pid $sleep_pid survived)"
else
  ok "timeout kills the test run's child processes"
fi
# Run the hook in the background, signal it mid-run, then check its test child died.
# exec makes $! the hook itself, whatever forks this bash version skips.
rm -f "$HOOK_TMP/sleep.pid" "$HOOK_TMP/watcher.pgid"
(cd "$HOOK_TMP/repo" && exec env FAKE_TEST_SLEEP=60 FAKE_SLEEP_PID_FILE="$HOOK_TMP/sleep.pid" \
  FAKE_WATCHER_PGID_FILE="$HOOK_TMP/watcher.pgid" PATH="$FAKE_PATH" bash "$PRE_PUSH" >/dev/null 2>&1) &
hook_pid=$!
for _ in $(seq 50); do [[ -s "$HOOK_TMP/sleep.pid" ]] && break; sleep 0.1; done
kill -TERM "$hook_pid" 2>/dev/null || true
wait "$hook_pid" 2>/dev/null || true
sleep_pid=$(cat "$HOOK_TMP/sleep.pid" 2>/dev/null || true)
if [[ -z $sleep_pid ]]; then
  fail "an interrupted push kills the test run (the fake test never started)"
elif kill -0 "$sleep_pid" 2>/dev/null; then
  kill "$sleep_pid"
  fail "an interrupted push kills the test run (pid $sleep_pid survived)"
else
  ok "an interrupted push kills the test run"
fi
# Check only the process group the fake recorded for this run's watcher.
# A killed process can take a moment to disappear, so allow up to 2s.
watcher_pgid=$(cat "$HOOK_TMP/watcher.pgid" 2>/dev/null || true)
if [[ -z $watcher_pgid ]]; then
  fail "an interrupted push kills the timeout watcher too (the watcher was never seen)"
else
  for _ in $(seq 20); do pgrep -g "$watcher_pgid" >/dev/null 2>&1 || break; sleep 0.1; done
  if pgrep -g "$watcher_pgid" >/dev/null 2>&1; then
    kill -KILL -- "-$watcher_pgid" 2>/dev/null || true
    fail "an interrupted push kills the timeout watcher too (group $watcher_pgid survived)"
  else
    ok "an interrupted push kills the timeout watcher too"
  fi
fi
# A signal the moment the test run starts still kills the run's children.
rm -f "$HOOK_TMP/sleep.pid"
hook_expect "a signal at test-run startup exits the push" fail '' \
  FAKE_TEST_SLEEP=60 FAKE_TEST_SIGNAL_PARENT=1 FAKE_SLEEP_PID_FILE="$HOOK_TMP/sleep.pid" PATH="$FAKE_PATH" bash "$PRE_PUSH"
sleep_pid=$(cat "$HOOK_TMP/sleep.pid" 2>/dev/null || true)
if [[ -n $sleep_pid ]] && kill -0 "$sleep_pid" 2>/dev/null; then
  kill "$sleep_pid"
  fail "a signal at test-run startup kills the run's children (pid $sleep_pid survived)"
else
  ok "a signal at test-run startup kills the run's children"
fi
hook_expect "passes when script tests and dart test pass" pass 'pre-push checks passed' PATH="$FAKE_PATH" bash "$PRE_PUSH"
hook_expect "unsets git's hook variables before running dart" pass 'pre-push checks passed' \
  "${LEAKED_GIT_ENV[@]}" PATH="$FAKE_PATH" bash "$PRE_PUSH"

########################################
# Summary
########################################

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
TOTAL=$(( PASS + FAIL ))
echo "Results: $PASS/$TOTAL passed"
if [[ $FAIL -gt 0 ]]; then
  echo "❌ $FAIL test(s) failed"
  exit 1
else
  echo "✅ All tests passed"
fi
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
