#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/lib.sh"

DATA_MOUNT="/data"
LABEL="MOLT_DATA"

find_data_device() {
  local root_src root_pk
  root_src="$(findmnt -n -o SOURCE /)"
  root_pk="$(lsblk -no PKNAME "${root_src}" 2>/dev/null || true)"

  lsblk -ndo NAME,TYPE | awk '$2=="disk"{print $1}' | while read -r d; do
    [[ "${d}" == "${root_pk}" ]] && continue
    if lsblk -nr "/dev/${d}" | awk '{print $7}' | grep -qE '^/'; then
      continue
    fi
    echo "/dev/${d}"
    return 0
  done
  return 1
}

wait_for_device() {
  log "Waiting for data volume device to attach..."
  for i in $(seq 1 120); do
    if dev="$(find_data_device)"; then
      echo "${dev}"
      return 0
    fi
    sleep 2
  done
  return 1
}

main() {
  require_root
  local dev
  dev="$(wait_for_device)" || die "Timed out waiting for an unattached non-root disk."

  log "Using data device: ${dev}"

  if ! blkid "${dev}" >/dev/null 2>&1; then
    log "No filesystem found. Formatting ${dev} as ext4 (label ${LABEL})"
    mkfs.ext4 -F -L "${LABEL}" "${dev}"
  else
    log "Filesystem already exists on ${dev}. Not formatting."
  fi

  mkdir -p "${DATA_MOUNT}"

  local uuid
  uuid="$(blkid -s UUID -o value "${dev}")"
  if ! grep -q "${uuid}" /etc/fstab; then
    log "Adding to /etc/fstab"
    echo "UUID=${uuid} ${DATA_MOUNT} ext4 noatime,nofail 0 2" >> /etc/fstab
  fi

  mountpoint -q "${DATA_MOUNT}" || mount "${DATA_MOUNT}"
  log "Mounted ${dev} at ${DATA_MOUNT}"
}

main "$@"
