#!/usr/bin/env bash
# Installs ovpm's shell completions for whichever of bash/zsh/fish are
# present on this system. Safe to re-run any time (e.g. after an update).
#
# Usage: scripts/install-completions.sh [bash|zsh|fish ...]
#   (no args) -- installs for every shell found on $PATH
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OVPM="$REPO_ROOT/ovpm"

shells=("$@")
if [[ ${#shells[@]} -eq 0 ]]; then
  for s in bash zsh fish; do
    command -v "$s" >/dev/null 2>&1 && shells+=("$s")
  done
fi

install_bash() {
  local dest="${XDG_DATA_HOME:-$HOME/.local/share}/bash-completion/completions/ovpm"
  mkdir -p "$(dirname "$dest")"
  "$OVPM" completion bash >"$dest"
  echo "bash:  installed to $dest"
  if ! pacman -Qq bash-completion >/dev/null 2>&1; then
    echo "       note: the 'bash-completion' package isn't installed, so bash"
    echo "       won't auto-load this. Either install it (pacman -S"
    echo "       bash-completion), or add this line to ~/.bashrc instead:"
    echo "         source $dest"
  fi
}

install_zsh() {
  local dest="/usr/local/share/zsh/site-functions/_ovpm"
  echo "zsh:   installing to $dest (already on \$fpath, needs sudo)"
  "$OVPM" completion zsh | sudo tee "$dest" >/dev/null
  echo "zsh:   installed. Open a new shell (or run 'compinit') to pick it up."
}

install_fish() {
  local dest="$HOME/.config/fish/completions/ovpm.fish"
  mkdir -p "$(dirname "$dest")"
  "$OVPM" completion fish >"$dest"
  echo "fish:  installed to $dest (auto-loaded, nothing else needed)"
}

for shell in "${shells[@]}"; do
  case "$shell" in
    bash) install_bash ;;
    zsh)  install_zsh ;;
    fish) install_fish ;;
    *)    echo "Unknown shell: $shell (expected bash, zsh, or fish)" >&2; exit 1 ;;
  esac
done
