#!/usr/bin/env bash
# Verifies the actual privilege gate using the UNMODIFIED script
# ($OVPM_REAL, no require_root stub) run as a genuine non-root test
# process: start/stop/restart/status must NOT require root themselves
# (matches how plain vpnctl always behaved), while sync/edit/remove must.

echo "-- 03_privilege_model --"
setup_sandbox

# Install a config directly (bypassing sync, which needs real root) so
# start/stop/status have something to act on.
cat "$SANDBOX/fixtures/webtest.ovpn" >"$SANDBOX/fake-etc/webtest.ovpn"
ln -sfn "$SANDBOX/fake-etc/webtest.ovpn" "$SANDBOX/fake-etc/webtest.conf"

assert_eq "sanity: this test process is not actually root" "0" "$([[ $EUID -ne 0 ]] && echo 0 || echo 1)"

echo "start/stop/restart/status must proceed without any root message"
out="$("$OVPM_REAL" start webtest 2>&1)"
assert_not_contains "start doesn't mention requiring root" "$out" "requires root"
assert_contains "start actually attempted to start webtest" "$out" "Starting VPN: webtest"

out="$("$OVPM_REAL" stop 2>&1)"
assert_not_contains "stop doesn't mention requiring root" "$out" "requires root"

out="$("$OVPM_REAL" status 2>&1)"
assert_not_contains "status doesn't mention requiring root" "$out" "requires root"

echo "sync/edit/remove must refuse to run without real root"
assert_failure "sync refuses as non-root" "$OVPM_REAL" sync
out="$("$OVPM_REAL" sync 2>&1)"
assert_contains "sync's refusal message mentions root" "$out" "requires root"

assert_failure "edit refuses as non-root" "$OVPM_REAL" edit webtest
assert_failure "remove refuses as non-root" "$OVPM_REAL" remove webtest

teardown_sandbox
