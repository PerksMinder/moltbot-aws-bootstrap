#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/lib.sh"

MOLTBOT_USER="moltbot"

main() {
  require_root

  # Ensure config dir exists
  install -d -m 0755 /etc/moltbot

  # Install systemd units
  install -m 0644 "$(dirname "$0")/../templates/molt-data.service" /etc/systemd/system/molt-data.service
  install -m 0644 "$(dirname "$0")/../templates/moltbot.service" /etc/systemd/system/moltbot.service

  # Logrotate for bootstrap logs
  install -m 0644 "$(dirname "$0")/../templates/logrotate-moltbot-bootstrap" /etc/logrotate.d/moltbot-bootstrap

  systemctl daemon-reload

  # Ensure runtime user + directories exist
  ensure_user "${MOLTBOT_USER}"
  ensure_dir "/data/.clawdbot" "${MOLTBOT_USER}:${MOLTBOT_USER}" 700
  ensure_dir "/data/workspace" "${MOLTBOT_USER}:${MOLTBOT_USER}" 750

  # If Docker is installed, allow moltbot user to access it
  if getent group docker >/dev/null 2>&1; then
    usermod -aG docker "${MOLTBOT_USER}" || true
  fi

  # Enable services (do not start here; bootstrap.sh controls sequencing/start)
  systemctl enable molt-data.service
  systemctl enable moltbot.service
}

main "$@"
