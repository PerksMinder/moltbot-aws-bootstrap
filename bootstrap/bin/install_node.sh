#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/lib.sh"

main() {
  require_root

  if command -v node >/dev/null 2>&1; then
    log "Node already installed: $(node -v)"
    return 0
  fi

  log "Installing Node.js 22.x (NodeSource)"
  curl -fsSL https://deb.nodesource.com/setup_22.x | bash -
  apt-get install -y nodejs

  log "Node installed: $(node -v), npm: $(npm -v)"
}

main "$@"
