#!/usr/bin/env bash
set -euo pipefail

log() { echo "[$(date -Is)] $*"; }
die() { echo "ERROR: $*" >&2; exit 1; }

require_root() {
  if [[ "${EUID}" -ne 0 ]]; then
    die "This script must run as root."
  fi
}

install_packages() {
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -y
  apt-get install -y --no-install-recommends     ca-certificates curl jq unzip gnupg lsb-release     apt-transport-https software-properties-common     util-linux e2fsprogs xfsprogs     python3 logrotate
}

ensure_user() {
  local user="$1"
  if ! id "${user}" >/dev/null 2>&1; then
    log "Creating user: ${user}"
    useradd -m -s /bin/bash "${user}"
    passwd -l "${user}" >/dev/null 2>&1 || true
  fi
}

ensure_dir() {
  local path="$1" owner="$2" mode="$3"
  mkdir -p "${path}"
  chown "${owner}" "${path}"
  chmod "${mode}" "${path}"
}

rand_token() {
  python3 - <<'PY'
import secrets, base64
b = secrets.token_bytes(48)
print(base64.urlsafe_b64encode(b).decode("utf-8").rstrip("="))
PY
}

aws_cli_install_if_missing() {
  if command -v aws >/dev/null 2>&1; then
    return 0
  fi

  log "Installing AWS CLI (v2) for Parameter Store access"
  tmpdir="$(mktemp -d)"
  pushd "$tmpdir" >/dev/null
  curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o awscliv2.zip
  unzip -q awscliv2.zip
  ./aws/install
  popd >/dev/null
  rm -rf "$tmpdir"
}
