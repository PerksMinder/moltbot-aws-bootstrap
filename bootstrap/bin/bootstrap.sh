#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/lib.sh"

MOLTBOT_USER="moltbot"

ENABLE_DOCKER="true"
ENABLE_BEDROCK="true"
BEDROCK_REGION="us-east-1"
PARAM_PREFIX=""

usage() {
  cat <<'USAGE'
bootstrap.sh [--enable-docker-sandboxing true|false] [--enable-bedrock true|false] [--bedrock-region us-east-1] [--param-prefix /moltbot/STACK]
USAGE
}

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --enable-docker-sandboxing) ENABLE_DOCKER="$2"; shift 2 ;;
      --enable-bedrock) ENABLE_BEDROCK="$2"; shift 2 ;;
      --bedrock-region) BEDROCK_REGION="$2"; shift 2 ;;
      --param-prefix) PARAM_PREFIX="$2"; shift 2 ;;
      -h|--help) usage; exit 0 ;;
      *) die "Unknown argument: $1" ;;
    esac
  done

  [[ -n "${PARAM_PREFIX}" ]] || die "--param-prefix is required."
}

disable_ssh() {
  systemctl disable --now ssh >/dev/null 2>&1 || true
  systemctl disable --now sshd >/dev/null 2>&1 || true
  apt-get purge -y openssh-server >/dev/null 2>&1 || true
}

seed_gateway_token_if_missing() {
  aws_cli_install_if_missing
  name="${PARAM_PREFIX}/gateway/token"
  existing="$(aws ssm get-parameter --with-decryption --name "${name}" --query 'Parameter.Value' --output text 2>/dev/null || true)"
  if [[ -n "${existing}" && "${existing}" != "None" ]]; then
    log "Gateway token already present in Parameter Store."
    return 0
  fi

  token="$(rand_token)"
  log "Seeding gateway token into Parameter Store: ${name}"
  aws ssm put-parameter --name "${name}" --type SecureString --overwrite --value "${token}" >/dev/null
}

write_moltbot_env() {
  install -d -m 0755 /etc/moltbot
  cat > /etc/moltbot/moltbot.env <<ENV
# Non-secret settings for the Moltbot gateway service.
CLAWDBOT_STATE_DIR=/data/.clawdbot
MOLT_PARAM_PREFIX=${PARAM_PREFIX}
MOLT_ENABLE_DOCKER_SANDBOXING=${ENABLE_DOCKER}
MOLT_ENABLE_BEDROCK=${ENABLE_BEDROCK}
AWS_REGION=${BEDROCK_REGION}
ENV
  chmod 600 /etc/moltbot/moltbot.env
}

install_guided_setup_cmd() {
  install -m 0755 /opt/moltbot/bootstrap/bin/setup-guided.sh /usr/local/bin/moltbot-setup
}

main() {
  require_root
  parse_args "$@"

  log "Installing prerequisites"
  install_packages

  log "Disabling SSH server (SSM-only access)"
  disable_ssh

  log "Ensuring moltbot user exists"
  ensure_user "${MOLTBOT_USER}"

  log "Installing + starting /data mount service (retries until EBS is attached)"
  install -m 0644 /opt/moltbot/bootstrap/templates/molt-data.service /etc/systemd/system/molt-data.service
  systemctl daemon-reload
  systemctl enable --now molt-data.service

  log "Waiting for /data to be mounted"
  for i in $(seq 1 360); do
    if mountpoint -q /data; then
      break
    fi
    sleep 5
  done
  mountpoint -q /data || die "/data was not mounted after waiting. Check: systemctl status molt-data.service"

  log "Installing Node.js"
  /opt/moltbot/bootstrap/bin/install_node.sh

  if [[ "${ENABLE_DOCKER}" == "true" ]]; then
    log "Installing Docker"
    /opt/moltbot/bootstrap/bin/install_docker.sh
  else
    log "Docker install skipped."
  fi

  log "Installing Moltbot"
  /opt/moltbot/bootstrap/bin/install_moltbot.sh

  log "Writing /etc/moltbot/moltbot.env"
  write_moltbot_env

  log "Seeding gateway token if needed"
  seed_gateway_token_if_missing

  log "Fetching runtime secrets"
  /opt/moltbot/bootstrap/bin/fetch-secrets.sh || true

  log "Configuring Moltbot config + service"
  /opt/moltbot/bootstrap/bin/configure_moltbot.sh
  /opt/moltbot/bootstrap/bin/install_service.sh

  log "Starting gateway service"
  systemctl restart moltbot || true

  log "Health checks"
  /opt/moltbot/bootstrap/bin/healthcheck.sh || true

  log "Installing guided setup command: moltbot-setup"
  install_guided_setup_cmd

  log "Bootstrap complete."
}

main "$@"
