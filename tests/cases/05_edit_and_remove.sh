#!/usr/bin/env bash
# edit/remove, using the stubbed $OVPM (these genuinely need root in real
# use, so we exercise their logic via the stub rather than $OVPM_REAL).

echo "-- 05_edit_and_remove --"
setup_sandbox

cat "$SANDBOX/fixtures/webtest.ovpn" >"$SANDBOX/fake-etc/webtest.ovpn"
ln -sfn "$SANDBOX/fake-etc/webtest.ovpn" "$SANDBOX/fake-etc/webtest.conf"

echo "edit opens the real .ovpn behind the .conf symlink"
out="$(EDITOR=cat "$OVPM" edit webtest)"
assert_contains "edit's EDITOR (cat) printed the real file's content" "$out" "remote example.test 1194 udp"

echo "edit on a nonexistent name fails cleanly"
assert_failure "edit errors for unknown name" "$OVPM" edit doesnotexist

echo "remove aborts on 'n'"
echo n | "$OVPM" remove webtest >/dev/null 2>&1
assert_file_exists "webtest.ovpn still present after aborted remove" "$SANDBOX/fake-etc/webtest.ovpn"

echo "remove deletes both files on 'y', checking is-active first"
: >"$SANDBOX/systemctl.log"
echo y | "$OVPM" remove webtest >/dev/null 2>&1
assert_file_missing "webtest.ovpn removed" "$SANDBOX/fake-etc/webtest.ovpn"
assert_file_missing "webtest.conf removed" "$SANDBOX/fake-etc/webtest.conf"
assert_contains "remove checked is-active before deleting" \
  "$(cat "$SANDBOX/systemctl.log")" "SYSTEMCTL_CALL: is-active --quiet openvpn-client@webtest.service"

teardown_sandbox
