#!/usr/bin/env bash
# Runs every tests/cases/*.sh file in order, each in its own fresh, fully
# isolated sandbox (see lib/harness.sh). Never touches the real
# /etc/openvpn/client or the real ~/.config/ovpm -- everything happens
# under /tmp/opencode.
#
# Usage: tests/run.sh [case-name-substring]
#   tests/run.sh                  # run everything
#   tests/run.sh privilege        # only run cases matching *privilege*

set -uo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
mkdir -p /tmp/opencode

# shellcheck source=lib/assert.sh
source "$DIR/lib/assert.sh"
# shellcheck source=lib/harness.sh
source "$DIR/lib/harness.sh"

filter="${1:-}"
total_pass=0
total_fail=0
failed_cases=()

for case_file in "$DIR"/cases/*.sh; do
  name="$(basename "$case_file" .sh)"
  if [[ -n "$filter" && "$name" != *"$filter"* ]]; then
    continue
  fi

  TESTS_PASS=0
  TESTS_FAIL=0
  # shellcheck source=/dev/null
  source "$case_file"
  teardown_sandbox 2>/dev/null || true

  total_pass=$((total_pass + TESTS_PASS))
  total_fail=$((total_fail + TESTS_FAIL))
  if [[ $TESTS_FAIL -gt 0 ]]; then
    failed_cases+=("$name")
  fi
done

echo
echo "======================================="
echo "  $total_pass passed, $total_fail failed"
echo "======================================="

if [[ $total_fail -gt 0 ]]; then
  echo "Failed cases: ${failed_cases[*]}"
  exit 1
fi

exit 0
