#!/usr/bin/env bash
# Verifies the exact systemctl unit names ovpm constructs, against the
# mocked systemctl -- in particular the running_vpns() pipeline bugfix
# (grep's exit code used to escape the pipe and skip the sed prefix-strip,
# so 'stop' would echo the full raw unit name instead of the short name,
# though the actual systemctl call happened to still work by accident).

echo "-- 04_systemctl_integration --"
setup_sandbox

cat "$SANDBOX/fixtures/webtest.ovpn" >"$SANDBOX/fake-etc/webtest.ovpn"
ln -sfn "$SANDBOX/fake-etc/webtest.ovpn" "$SANDBOX/fake-etc/webtest.conf"

: >"$SANDBOX/systemctl.log"
"$OVPM" start webtest >/dev/null
assert_contains "start calls systemctl start with the correct unit name" \
  "$(cat "$SANDBOX/systemctl.log")" "SYSTEMCTL_CALL: start openvpn-client@webtest.service"

: >"$SANDBOX/systemctl.log"
out="$("$OVPM" stop 2>&1)"
assert_contains "stop prints the clean short name, not the raw unit string" "$out" "Stopping VPN: webtest"
assert_not_contains "stop message does not leak the openvpn-client@ prefix" "$out" "Stopping VPN: openvpn-client@"
assert_contains "stop calls systemctl stop with the correct reconstructed unit name" \
  "$(cat "$SANDBOX/systemctl.log")" "SYSTEMCTL_CALL: stop openvpn-client@webtest.service"

: >"$SANDBOX/systemctl.log"
"$OVPM" status >/dev/null
assert_contains "status calls systemctl status with the unit wildcard" \
  "$(cat "$SANDBOX/systemctl.log")" "SYSTEMCTL_CALL: status openvpn-client@* --no-pager"

: >"$SANDBOX/systemctl.log"
"$OVPM" restart webtest >/dev/null
log="$(cat "$SANDBOX/systemctl.log")"
assert_contains "restart stops then starts, in that order" "$log" \
  "$(printf 'SYSTEMCTL_CALL: list-units --type=service --state=running\nSYSTEMCTL_CALL: stop openvpn-client@webtest.service\nSYSTEMCTL_CALL: start openvpn-client@webtest.service')"

teardown_sandbox
