#!/usr/bin/env bash

set -euo pipefail

: "${VM_NAME:?VM_NAME is required}"
: "${WORK_DIR:?WORK_DIR is required}"

log() {
  printf '[vbox] %s\n' "$*"
}

if VBoxManage showvminfo "${VM_NAME}" >/dev/null 2>&1; then
  log "Found VM ${VM_NAME}."
  if VBoxManage list runningvms | grep -Fq "\"${VM_NAME}\""; then
    log "Powering off ${VM_NAME}."
    VBoxManage controlvm "${VM_NAME}" poweroff >/dev/null 2>&1 || true
  fi

  log "Unregistering and deleting ${VM_NAME}."
  VBoxManage unregistervm "${VM_NAME}" --delete
else
  log "VM ${VM_NAME} does not exist; nothing to unregister."
fi

log "Removing VM workspace ${WORK_DIR}/${VM_NAME}."
rm -rf "${WORK_DIR}/${VM_NAME}"
