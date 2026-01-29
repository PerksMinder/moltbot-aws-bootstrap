#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/lib.sh"

main() {
  require_root

  if command -v moltbot >/dev/null 2>&1; then
    log "Moltbot already installed: $(moltbot --version 2>/dev/null || echo 'version unknown')"
    return 0
  fi

  log "Installing Moltbot via official installer"
  curl -fsSL https://molt.bot/install.sh | bash

  command -v moltbot >/dev/null 2>&1 || die "Moltbot install completed but 'moltbot' command not found."
}

main "$@"
