#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/lib.sh"

MOLTBOT_USER="moltbot"
STATE_DIR="/data/.clawdbot"
WORKSPACE_DIR="/data/workspace"
CONFIG_PATH="${STATE_DIR}/moltbot.json"

main() {
  require_root
  ensure_dir "${STATE_DIR}" "${MOLTBOT_USER}:${MOLTBOT_USER}" 700
  ensure_dir "${WORKSPACE_DIR}" "${MOLTBOT_USER}:${MOLTBOT_USER}" 750

  if [[ -f "${CONFIG_PATH}" ]]; then
    log "Config already exists: ${CONFIG_PATH}"
    return 0
  fi

  # Load feature flags if present
  if [[ -f /etc/moltbot/moltbot.env ]]; then
    # shellcheck disable=SC1091
    source /etc/moltbot/moltbot.env
  fi

  enable_docker="${MOLT_ENABLE_DOCKER_SANDBOXING:-true}"
  enable_bedrock="${MOLT_ENABLE_BEDROCK:-true}"

  log "Writing default config: ${CONFIG_PATH} (docker_sandbox=${enable_docker}, bedrock=${enable_bedrock})"

  python3 - <<PY
import json
enable_docker = ("${enable_docker}".lower() == "true")
enable_bedrock = ("${enable_bedrock}".lower() == "true")

cfg = {
  "gateway": {
    "mode": "local",
    "bind": "loopback",
    "port": 18789,
    "auth": {
      "mode": "token",
      "token": "${CLAWDBOT_GATEWAY_TOKEN}"
    }
  },
  "agents": {
    "defaults": {
      "workspace": "/data/workspace",
      "userTimezone": "America/Chicago"
    }
  }
}

if enable_docker:
  cfg["agents"]["defaults"]["sandbox"] = {
    "mode": "all",
    "scope": "session",
    "workspaceAccess": "rw",
    "docker": { "network": "none" }
  }

if enable_bedrock:
  cfg["models"] = {
    "bedrockDiscovery": {
      "enabled": True,
      "providerFilter": ["anthropic"]
    }
  }

print(json.dumps(cfg, indent=2))
PY

  chown "${MOLTBOT_USER}:${MOLTBOT_USER}" "${CONFIG_PATH}"
  chmod 600 "${CONFIG_PATH}"
}

main "$@"
