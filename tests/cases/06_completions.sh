#!/usr/bin/env bash
# Generated completion scripts must at least be syntactically valid in
# their target shell, and bash's dynamic name-completion must actually
# pull live VPN names.

echo "-- 06_completions --"
setup_sandbox

"$OVPM" completion bash >"$SANDBOX/comp.bash"
assert_success "bash completion script is syntactically valid" bash -n "$SANDBOX/comp.bash"

if command -v zsh >/dev/null 2>&1; then
  "$OVPM" completion zsh >"$SANDBOX/comp.zsh"
  assert_success "zsh completion script is syntactically valid" zsh -n "$SANDBOX/comp.zsh"
else
  echo "  skip - zsh not installed"
fi

if command -v fish >/dev/null 2>&1; then
  "$OVPM" completion fish >"$SANDBOX/comp.fish"
  assert_success "fish completion script is syntactically valid" fish -n "$SANDBOX/comp.fish"
else
  echo "  skip - fish not installed"
fi

assert_failure "completion with an unsupported shell name fails" "$OVPM" completion powershell

echo "dynamic name completion (bash) pulls live VPN names"
cat "$SANDBOX/fixtures/webtest.ovpn" >"$SANDBOX/fake-etc/webtest.ovpn"
ln -sfn "$SANDBOX/fake-etc/webtest.ovpn" "$SANDBOX/fake-etc/webtest.conf"

reply="$(bash -c '
  source "'"$SANDBOX/comp.bash"'"
  ovpm() { "'"$OVPM"'" "$@"; }
  COMP_WORDS=(ovpm start "")
  COMP_CWORD=2
  _ovpm_completions
  echo "${COMPREPLY[*]}"
')"
assert_eq "start <TAB> completes to the one installed VPN name" "webtest" "$reply"

teardown_sandbox
