#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/lib.sh"

CONFIG_PATH="/data/.clawdbot/moltbot.json"

prompt_secret() {
  local prompt="$1"
  local var
  read -r -s -p "${prompt}: " var
  echo
  echo "${var}"
}

prompt_plain() {
  local prompt="$1"
  local var
  read -r -p "${prompt}: " var
  echo "${var}"
}

put_param_secure() {
  local name="$1" value="$2"
  aws ssm put-parameter --name "${name}" --type SecureString --overwrite --value "${value}" >/dev/null
}

ensure_config_has_telegram_channel() {
  python3 - <<'PY'
import json, pathlib
p = pathlib.Path("/data/.clawdbot/moltbot.json")
cfg = json.loads(p.read_text())
cfg.setdefault("channels", {})
cfg["channels"].setdefault("telegram", {})
cfg["channels"]["telegram"].setdefault("token", "${TELEGRAM_BOT_TOKEN}")
cfg["channels"]["telegram"].setdefault("allowFrom", [])
p.write_text(json.dumps(cfg, indent=2) + "\n")
PY
  chown moltbot:moltbot "${CONFIG_PATH}"
  chmod 600 "${CONFIG_PATH}"
}

set_telegram_allowfrom() {
  local ids_csv="$1"
  python3 - <<PY
import json, pathlib
p = pathlib.Path("${CONFIG_PATH}")
cfg = json.loads(p.read_text())
cfg.setdefault("channels", {}).setdefault("telegram", {})
ids = [x.strip() for x in "${ids_csv}".split(",") if x.strip()]
out=[]
for x in ids:
  try:
    out.append(int(x))
  except:
    out.append(x)
cfg["channels"]["telegram"]["allowFrom"] = out
p.write_text(json.dumps(cfg, indent=2) + "\n")
PY
  chown moltbot:moltbot "${CONFIG_PATH}"
  chmod 600 "${CONFIG_PATH}"
}

main() {
  require_root
  aws_cli_install_if_missing

  # shellcheck disable=SC1091
  source /etc/moltbot/moltbot.env
  [[ -n "${MOLT_PARAM_PREFIX:-}" ]] || die "MOLT_PARAM_PREFIX missing in /etc/moltbot/moltbot.env"
  log "Guided setup uses Parameter Store prefix: ${MOLT_PARAM_PREFIX}"

  echo
  echo "1) Gateway token (for Control UI)"
  gw="$(rand_token)"
  put_param_secure "${MOLT_PARAM_PREFIX}/gateway/token" "${gw}"
  log "Stored gateway token in Parameter Store: ${MOLT_PARAM_PREFIX}/gateway/token"

  echo
  echo "2) Provider API keys (optional). Leave blank to skip."
  openai="$(prompt_secret "OpenAI API key (optional)")"
  [[ -n "${openai}" ]] && put_param_secure "${MOLT_PARAM_PREFIX}/openai/api_key" "${openai}"

  anthropic="$(prompt_secret "Anthropic API key (optional)")"
  [[ -n "${anthropic}" ]] && put_param_secure "${MOLT_PARAM_PREFIX}/anthropic/api_key" "${anthropic}"

  zai="$(prompt_secret "Z.AI API key (optional)")"
  [[ -n "${zai}" ]] && put_param_secure "${MOLT_PARAM_PREFIX}/zai/api_key" "${zai}"

  echo
  echo "3) Telegram (optional)"
  setup_tg="$(prompt_plain "Configure Telegram now? (y/N)")"
  if [[ "${setup_tg,,}" == "y" || "${setup_tg,,}" == "yes" ]]; then
    tg_token="$(prompt_secret "Telegram bot token")"
    [[ -n "${tg_token}" ]] || die "Telegram token required if enabling Telegram."
    put_param_secure "${MOLT_PARAM_PREFIX}/telegram/token" "${tg_token}"
    ensure_config_has_telegram_channel

    allow_ids="$(prompt_plain "Telegram allowFrom user IDs (comma-separated)")"
    [[ -n "${allow_ids}" ]] && set_telegram_allowfrom "${allow_ids}"
  else
    log "Skipping Telegram configuration."
  fi

  log "Reloading secrets and restarting gateway"
  /opt/moltbot/bootstrap/bin/fetch-secrets.sh || true
  systemctl restart moltbot || true

  echo
  echo "Setup complete."
  echo "Gateway token is at: ${MOLT_PARAM_PREFIX}/gateway/token"
  echo "Next: use SSM port forwarding to reach http://localhost:18789"
}

main "$@"
