#!/bin/sh
# Each directory under tests/fixtures/ is a workspace whose use of this module is
# wrong. The bazel command in its command.txt must fail, and the output must
# contain the text in expected_error.txt.
#
# Usage: tests/extension_errors_test.sh [<fixture>...]
# Env:   BAZEL (default: bazel), BAZEL_STARTUP_OPTS (e.g. --nohome_rc).
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
bazel=${BAZEL:-bazel}
startup=${BAZEL_STARTUP_OPTS:-}
[ $# -gt 0 ] || set -- $(cd "$root/tests/fixtures" && for d in */; do echo "${d%/}"; done)

failed=""
for fixture in "$@"; do
  dir="$root/tests/fixtures/$fixture"
  expected=$(cat "$dir/expected_error.txt")
  command=$(cat "$dir/command.txt")
  # shellcheck disable=SC2086 # startup options and the command are word lists on purpose
  if output=$(cd "$dir" && $bazel $startup $command 2>&1); then
    echo "FAIL $fixture: expected an error, but 'bazel $command' succeeded"; failed="$failed $fixture"
  elif printf '%s' "$output" | grep -q -F -- "$expected"; then
    echo "ok   $fixture: fails with '$expected'"
  else
    echo "FAIL $fixture: error does not contain '$expected':"; printf '%s\n' "$output" | grep -E 'ERROR|Error' | head -5
    failed="$failed $fixture"
  fi
  (cd "$dir" && $bazel $startup shutdown) >/dev/null 2>&1 || true
done

[ -z "$failed" ] || { echo "fixtures failed:$failed"; exit 1; }
echo "all fixtures fail as expected"
