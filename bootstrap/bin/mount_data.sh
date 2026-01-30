#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/lib.sh"

DATA_MOUNT="/data"
LABEL="MOLT_DATA"

root_disk_name() {
  local root_part
  root_part="$(lsblk -nrpo NAME,MOUNTPOINT | awk '$2=="/"{print $1; exit}')"
  if [[ -n "${root_part}" ]]; then
    echo "${root_part}" | sed -E 's#^/dev/##' | sed -E 's/p?[0-9]+$//'
    return 0
  fi

  local src
  src="$(findmnt -n -o SOURCE / 2>/dev/null || true)"
  if [[ -n "${src}" && -e "${src}" ]]; then
    lsblk -no PKNAME "${src}" 2>/dev/null || true
  fi
}

find_data_device() {
  local rootdisk
  rootdisk="$(root_disk_name || true)"

  lsblk -ndo NAME,TYPE | awk '$2=="disk"{print $1}' | while read -r d; do
    [[ -n "${rootdisk}" && "${d}" == "${rootdisk}" ]] && continue

    # Skip if any partition on this disk is mounted
    if lsblk -nr "/dev/${d}" | awk '{print $7}' | grep -qE '^/'; then
      continue
    fi

    echo "/dev/${d}"
    return 0
  done
  return 1
}

main() {
  require_root

  dev="$(find_data_device)" || die "No unattached non-root disk found yet. EBS may still be attaching."

  log "Using data device: ${dev}"

  if ! blkid "${dev}" >/dev/null 2>&1; then
    log "No filesystem found. Formatting ${dev} as ext4 (label ${LABEL})"
    mkfs.ext4 -F -L "${LABEL}" "${dev}"
  else
    log "Filesystem already exists on ${dev}. Not formatting."
  fi

  mkdir -p "${DATA_MOUNT}"

  uuid="$(blkid -s UUID -o value "${dev}")"
  if ! grep -q "${uuid}" /etc/fstab; then
    log "Adding to /etc/fstab"
    echo "UUID=${uuid} ${DATA_MOUNT} ext4 noatime,nofail 0 2" >> /etc/fstab
  fi

  mountpoint -q "${DATA_MOUNT}" || mount "${DATA_MOUNT}"
  log "Mounted ${dev} at ${DATA_MOUNT}"
}

main "$@"
