#!/usr/bin/env bash
# sync's core install/secret-resolution logic, run as if root (via the
# stubbed $OVPM), against fake profiles/configs -- never the real system.

echo "-- 01_sync_and_secrets --"
setup_sandbox

assert_eq "list on empty VPN_DIR returns nothing, exit 0" \
  "" "$("$OVPM" list)"

echo "certonly.ovpn (no auth-user-pass) -> installs, no secret line added"
cp "$SANDBOX/fixtures/certonly.ovpn" "$OVPM_CONFIG_DIR/profiles/certonly.ovpn"
out="$("$OVPM" sync 2>&1)"
assert_contains "sync reports certonly installed with no secret" "$out" "Synced certonly (secret: none)"
assert_file_exists "certonly.ovpn installed" "$SANDBOX/fake-etc/certonly.ovpn"
assert_eq "certonly.conf symlinks to certonly.ovpn" \
  "$SANDBOX/fake-etc/certonly.ovpn" "$(readlink "$SANDBOX/fake-etc/certonly.conf")"
assert_eq "installed certonly.ovpn has no auth-user-pass line" \
  "" "$(grep '^auth-user-pass' "$SANDBOX/fake-etc/certonly.ovpn" || true)"

echo "webtest.ovpn (has auth-user-pass) + shared secret -> resolved and wired up"
cp "$SANDBOX/fixtures/webtest.ovpn" "$OVPM_CONFIG_DIR/profiles/webtest.ovpn"
"$OVPM" secret set-all "$SANDBOX/fixtures/shared-secret.txt" >/dev/null
out="$("$OVPM" sync 2>&1)"
assert_contains "sync reports webtest using shared secret" "$out" "Synced webtest (secret: shared)"
assert_contains "certonly re-synced still reports 'none' (unaffected by shared secret)" "$out" "certonly (secret: none)"
assert_eq "webtest.ovpn auth-user-pass now points at shared.auth" \
  "auth-user-pass ${SANDBOX}/fake-etc/shared.auth" \
  "$(grep '^auth-user-pass' "$SANDBOX/fake-etc/webtest.ovpn")"
assert_eq "shared.auth content matches staged secret" \
  "$(cat "$SANDBOX/fixtures/shared-secret.txt")" "$(cat "$SANDBOX/fake-etc/shared.auth")"

echo "per-config secret override takes precedence over shared"
"$OVPM" secret set webtest "$SANDBOX/fixtures/webtest-secret.txt" >/dev/null
out="$("$OVPM" sync 2>&1)"
assert_contains "sync reports webtest now using per-config secret" "$out" "Synced webtest (secret: per-config)"
assert_eq "webtest.ovpn auth-user-pass now points at webtest.auth" \
  "auth-user-pass ${SANDBOX}/fake-etc/webtest.auth" \
  "$(grep '^auth-user-pass' "$SANDBOX/fake-etc/webtest.ovpn")"

echo "unset falls back to shared on next sync"
"$OVPM" secret unset webtest >/dev/null
out="$("$OVPM" sync 2>&1)"
assert_contains "sync reports webtest back on shared secret" "$out" "Synced webtest (secret: shared)"

echo "secret status accuracy"
out="$("$OVPM" secret status)"
assert_contains "certonly flagged as having no auth-user-pass line" "$out" \
  "certonly     shared (no auth-user-pass line, ignored by sync)"
assert_contains "webtest shown as shared" "$out" "webtest      shared"

teardown_sandbox
