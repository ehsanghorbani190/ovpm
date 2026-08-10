#!/usr/bin/env bash
# sync must be a true no-op (and say so) once nothing has changed, and
# --dry-run must accurately preview that -- these were real bugs caught
# during manual testing, now locked in as regression tests.

echo "-- 02_idempotency_and_dryrun --"
setup_sandbox

cp "$SANDBOX/fixtures/webtest.ovpn" "$OVPM_CONFIG_DIR/profiles/webtest.ovpn"

echo "fresh dry-run before anything is installed -> reports 'would install'"
out="$("$OVPM" sync --dry-run 2>&1)"
assert_contains "dry-run says it would install webtest" "$out" "would install webtest.ovpn"
assert_file_missing "dry-run must not actually create anything" "$SANDBOX/fake-etc/webtest.ovpn"

echo "real sync installs it"
"$OVPM" sync >/dev/null

echo "immediate re-sync (non-quiet) -> must say 'Up to date', not 'Synced'"
out="$("$OVPM" sync 2>&1)"
assert_contains "second sync reports up to date" "$out" "Up to date: webtest (secret: none)"
assert_not_contains "second sync does not claim to have synced anything" "$out" "Synced webtest"

echo "dry-run on an already-installed, unchanged config -> 'up to date', not 'would install'"
out="$("$OVPM" sync --dry-run 2>&1)"
assert_contains "dry-run reports up to date" "$out" "up to date: webtest"
assert_not_contains "dry-run does not claim it would install" "$out" "would install"

echo "quiet sync (as used internally by 'start') stays silent when nothing changed"
out="$("$OVPM" sync --quiet 2>&1)"
assert_eq "quiet sync with nothing to do prints nothing" "" "$out"

echo "staging a new secret makes the config need updating again"
"$OVPM" secret set-all "$SANDBOX/fixtures/shared-secret.txt" >/dev/null
out="$("$OVPM" sync --dry-run 2>&1)"
assert_contains "dry-run now reports it would use the shared secret" "$out" "would use shared secret"
out="$("$OVPM" sync 2>&1)"
assert_contains "real sync now reports Synced again" "$out" "Synced webtest (secret: shared)"

echo "and immediately settles back to up to date"
out="$("$OVPM" sync 2>&1)"
assert_contains "sync settles back to up to date" "$out" "Up to date: webtest (secret: shared)"

teardown_sandbox
