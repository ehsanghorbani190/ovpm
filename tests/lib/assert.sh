#!/usr/bin/env bash
# Minimal assertion helpers shared by all test cases. Never exits the suite
# on a failed assertion -- just records it and keeps going, so one broken
# case doesn't hide failures elsewhere in the same file.

TESTS_PASS=0
TESTS_FAIL=0

_ok() {
  TESTS_PASS=$((TESTS_PASS + 1))
  echo "  ok - $1"
}

_fail() {
  TESTS_FAIL=$((TESTS_FAIL + 1))
  echo "  FAIL - $1"
  shift
  local line
  for line in "$@"; do
    echo "      $line"
  done
}

assert_eq() {
  local desc="$1" expected="$2" actual="$3"
  if [[ "$expected" == "$actual" ]]; then
    _ok "$desc"
  else
    _fail "$desc" "expected: $expected" "actual:   $actual"
  fi
}

assert_contains() {
  local desc="$1" haystack="$2" needle="$3"
  if [[ "$haystack" == *"$needle"* ]]; then
    _ok "$desc"
  else
    _fail "$desc" "expected to contain: $needle" "actual: $haystack"
  fi
}

assert_not_contains() {
  local desc="$1" haystack="$2" needle="$3"
  if [[ "$haystack" != *"$needle"* ]]; then
    _ok "$desc"
  else
    _fail "$desc" "expected NOT to contain: $needle" "actual: $haystack"
  fi
}

assert_success() {
  local desc="$1"; shift
  if "$@" >/tmp/opencode/ovpm-tests-out 2>&1; then
    _ok "$desc"
  else
    _fail "$desc" "command failed: $*" "output: $(cat /tmp/opencode/ovpm-tests-out)"
  fi
}

assert_failure() {
  local desc="$1"; shift
  if ! "$@" >/tmp/opencode/ovpm-tests-out 2>&1; then
    _ok "$desc"
  else
    _fail "$desc" "expected failure, command succeeded: $*"
  fi
}

assert_file_exists() {
  local desc="$1" path="$2"
  if [[ -e "$path" ]]; then
    _ok "$desc"
  else
    _fail "$desc" "expected file to exist: $path"
  fi
}

assert_file_missing() {
  local desc="$1" path="$2"
  if [[ ! -e "$path" ]]; then
    _ok "$desc"
  else
    _fail "$desc" "expected file NOT to exist: $path"
  fi
}
