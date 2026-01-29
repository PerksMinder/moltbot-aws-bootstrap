#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/lib.sh"

MOLTBOT_USER="moltbot"

main() {
  require_root

  install -d -m 0755 /etc/moltbot

  install -m 0644 "$(dirname "$0")/../templates/moltbot.service" /etc/systemd/system/moltbot.service
  install -m 0644 "$(dirname "$0")/../templates/logrotate-moltbot-bootstrap" /etc/logrotate.d/moltbot-bootstrap
  systemctl daemon-reload

  ensure_user "${MOLTBOT_USER}"
  ensure_dir "/data/.clawdbot" "${MOLTBOT_USER}:${MOLTBOT_USER}" 700
  ensure_dir "/data/workspace" "${MOLTBOT_USER}:${MOLTBOT_USER}" 750

  if getent group docker >/dev/null 2>&1; then
    usermod -aG docker "${MOLTBOT_USER}" || true
  fi

  systemctl enable moltbot.service
}

main "$@"
