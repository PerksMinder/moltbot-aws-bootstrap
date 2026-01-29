#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/lib.sh"

main() {
  require_root

  if command -v docker >/dev/null 2>&1; then
    log "Docker already installed: $(docker --version || true)"
    return 0
  fi

  log "Installing Docker (official repo)"
  install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
  chmod a+r /etc/apt/keyrings/docker.gpg

  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "$VERSION_CODENAME") stable"     | tee /etc/apt/sources.list.d/docker.list > /dev/null

  apt-get update -y
  apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
  systemctl enable --now docker

  log "Docker installed: $(docker --version || true)"
}

main "$@"
