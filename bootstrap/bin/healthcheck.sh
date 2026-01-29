#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/lib.sh"

main() {
  log "Healthcheck: moltbot binary"
  command -v moltbot >/dev/null

  log "Healthcheck: service status (best-effort)"
  systemctl is-active moltbot >/dev/null || true

  log "Healthcheck: gateway port listening (127.0.0.1:18789) (best-effort)"
  ss -ltn | grep -q ":18789" || true

  log "Healthcheck complete."
}

main "$@"
