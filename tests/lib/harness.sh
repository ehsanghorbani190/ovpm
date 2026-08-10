#!/usr/bin/env bash
# Sandbox harness: every test case gets its own fresh, fully isolated
# sandbox under /tmp/opencode -- never the real /etc/openvpn/client or the
# real ~/.config/ovpm. Call setup_sandbox at the top of a case file, use
# $OVPM to invoke the script under test, then teardown_sandbox at the end
# (run.sh also does a final cleanup as a backstop).

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

setup_sandbox() {
  SANDBOX="$(mktemp -d /tmp/opencode/ovpm-test.XXXXXX)"
  mkdir -p "$SANDBOX/fake-etc" "$SANDBOX/fake-home/.config/ovpm/profiles" \
    "$SANDBOX/fake-home/.config/ovpm/secrets" "$SANDBOX/bin" "$SANDBOX/fixtures"

  cat >"$SANDBOX/bin/systemctl" <<'MOCK'
#!/usr/bin/env bash
# Records every invocation; simulates exactly one running unit
# (openvpn-client@webtest.service) so stop/status/is-active have something
# real to react to, without ever touching the actual system.
echo "SYSTEMCTL_CALL: $*" >> "$SANDBOX_LOG_DIR/systemctl.log"
case "$1" in
  list-units)
    echo "openvpn-client@webtest.service loaded active running OpenVPN tunnel for webtest"
    ;;
  is-active)
    [[ "$2" == "openvpn-client@webtest.service" ]] && exit 0 || exit 3
    ;;
  start|stop|status) exit 0 ;;
  *) exit 0 ;;
esac
MOCK
  chmod +x "$SANDBOX/bin/systemctl"
  # The mock needs to know where to log without inheriting complex quoting;
  # bake the path in via a wrapper env instead of substitution above.
  sed -i "s#\$SANDBOX_LOG_DIR#$SANDBOX#" "$SANDBOX/bin/systemctl"

  # Two copies of the script under test:
  #   $OVPM      -- require_root stubbed to a no-op, since nothing in this
  #                 suite actually runs as root. Used for exercising
  #                 sync/edit/remove logic as if root, without needing it.
  #   $OVPM_REAL -- completely unmodified. Used specifically to verify the
  #                 privilege model itself: that sync/edit/remove correctly
  #                 refuse to run without real root, and that
  #                 start/stop/restart/status correctly do NOT gate on it.
  # Both point VPN_DIR/OVPM_CONFIG_DIR at the sandbox via the env vars the
  # real script already supports -- no sed-patching of paths needed.
  OVPM="$SANDBOX/ovpm-under-test"
  cp "$REPO_ROOT/ovpm" "$OVPM"
  sed -i '/^require_root() {/,/^}/c\
require_root() {\
  return 0\
}' "$OVPM"
  # We're not actually root in this test process, so chown would fail even
  # though the require_root stub above lets us past the privilege gate.
  # Strip the ownership flags for the test copy only; the real script (and
  # $OVPM_REAL below) is untouched.
  sed -i 's/-o root -g root //g' "$OVPM"
  chmod +x "$OVPM"

  OVPM_REAL="$SANDBOX/ovpm-real"
  cp "$REPO_ROOT/ovpm" "$OVPM_REAL"
  chmod +x "$OVPM_REAL"

  export PATH="$SANDBOX/bin:$PATH"
  export OVPM_CONFIG_DIR="$SANDBOX/fake-home/.config/ovpm"
  export OVPM_VPN_DIR="$SANDBOX/fake-etc"
  unset SUDO_USER

  # Standard fixtures shared by most cases.
  cat >"$SANDBOX/fixtures/webtest.ovpn" <<'EOF'
client
dev tun
remote example.test 1194 udp
auth-user-pass /etc/openvpn/client/credits
EOF

  cat >"$SANDBOX/fixtures/certonly.ovpn" <<'EOF'
client
dev tun
remote example2.test 1194 udp
EOF

  cat >"$SANDBOX/fixtures/shared-secret.txt" <<'EOF'
shared-user
shared-pass
EOF

  cat >"$SANDBOX/fixtures/webtest-secret.txt" <<'EOF'
webtest-user
webtest-pass
EOF
}

teardown_sandbox() {
  [[ -n "${SANDBOX:-}" && -d "$SANDBOX" ]] && rm -rf "$SANDBOX"
}
