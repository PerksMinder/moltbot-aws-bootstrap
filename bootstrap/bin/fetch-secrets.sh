#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/lib.sh"

OUT_DIR="/run/moltbot"
OUT_FILE="${OUT_DIR}/secrets.env"

main() {
  require_root
  mkdir -p "${OUT_DIR}"
  chmod 700 "${OUT_DIR}"

  if [[ -f /etc/moltbot/moltbot.env ]]; then
    # shellcheck disable=SC1091
    source /etc/moltbot/moltbot.env
  fi

  [[ -n "${MOLT_PARAM_PREFIX:-}" ]] || die "MOLT_PARAM_PREFIX not set in /etc/moltbot/moltbot.env"

  if ! command -v aws >/dev/null 2>&1; then
    log "AWS CLI not found. Skipping secret fetch."
    return 0
  fi

  fetch_param() {
    local name="$1"
    aws ssm get-parameter --with-decryption --name "${name}" --query 'Parameter.Value' --output text 2>/dev/null || true
  }

  umask 077
  : > "${OUT_FILE}"

  gw="$(fetch_param "${MOLT_PARAM_PREFIX}/gateway/token")"
  [[ -n "${gw}" && "${gw}" != "None" ]] && echo "CLAWDBOT_GATEWAY_TOKEN=${gw}" >> "${OUT_FILE}"

  openai="$(fetch_param "${MOLT_PARAM_PREFIX}/openai/api_key")"
  [[ -n "${openai}" && "${openai}" != "None" ]] && echo "OPENAI_API_KEY=${openai}" >> "${OUT_FILE}"

  anthropic="$(fetch_param "${MOLT_PARAM_PREFIX}/anthropic/api_key")"
  [[ -n "${anthropic}" && "${anthropic}" != "None" ]] && echo "ANTHROPIC_API_KEY=${anthropic}" >> "${OUT_FILE}"

  zai="$(fetch_param "${MOLT_PARAM_PREFIX}/zai/api_key")"
  [[ -n "${zai}" && "${zai}" != "None" ]] && echo "ZAI_API_KEY=${zai}" >> "${OUT_FILE}"

  tg="$(fetch_param "${MOLT_PARAM_PREFIX}/telegram/token")"
  [[ -n "${tg}" && "${tg}" != "None" ]] && echo "TELEGRAM_BOT_TOKEN=${tg}" >> "${OUT_FILE}"

  chmod 600 "${OUT_FILE}"
  log "Secrets fetched into ${OUT_FILE}"
}

main "$@"
