#!/usr/bin/env bash

set -euo pipefail

: "${VM_NAME:?VM_NAME is required}"
: "${BASE_IMAGE:?BASE_IMAGE is required}"
: "${VM_CPUS:?VM_CPUS is required}"
: "${VM_MEMORY:?VM_MEMORY is required}"
: "${SSH_HOST_PORT:?SSH_HOST_PORT is required}"
: "${SSH_USERNAME:?SSH_USERNAME is required}"
: "${SSH_PUBLIC_KEY:?SSH_PUBLIC_KEY is required}"
: "${WORK_DIR:?WORK_DIR is required}"

if [[ ! ${SSH_HOST_BIND+x} ]]; then
  echo "SSH_HOST_BIND is required; use an empty value to bind all host interfaces." >&2
  exit 1
fi

: "${HTTP_HOST_PORT:?HTTP_HOST_PORT is required}"

log() {
  printf '\n[vbox] %s\n' "$*"
}

detail() {
  printf '[vbox]   %s\n' "$*"
}

BOX_DIR="${WORK_DIR}/${VM_NAME}/box"
SEED_DIR="${WORK_DIR}/${VM_NAME}/seed"
SEED_ISO="${WORK_DIR}/${VM_NAME}/seed.iso"

if VBoxManage showvminfo "${VM_NAME}" >/dev/null 2>&1; then
  log "Removing existing VM named ${VM_NAME}"
  "${BASH_SOURCE%/*}/vbox-destroy.sh"
fi

log "Preparing local VM workspace"
detail "Work directory: ${WORK_DIR}/${VM_NAME}"
mkdir -p "${BOX_DIR}" "${SEED_DIR}"

log "Extracting VirtualBox Vagrant box"
detail "Source archive: ${BASE_IMAGE}"
tar -xzf "${BASE_IMAGE}" -C "${BOX_DIR}"

log "Writing NoCloud seed data"
detail "Seed ISO: ${SEED_ISO}"
cat >"${SEED_DIR}/meta-data" <<EOF
instance-id: ${VM_NAME}
local-hostname: ${VM_NAME}
EOF

# The Vagrant box is a generic cloud image. This seed ISO is how the demo
# injects the desired SSH user/key without relying on Vagrant itself.
cat >"${SEED_DIR}/user-data" <<EOF
#cloud-config
hostname: ${VM_NAME}
manage_etc_hosts: true

users:
  - default
  - name: ${SSH_USERNAME}
    groups: sudo
    shell: /bin/bash
    sudo: ALL=(ALL) NOPASSWD:ALL
    ssh_authorized_keys:
      - ${SSH_PUBLIC_KEY}

package_update: true
package_upgrade: false

packages:
  - openssh-server

runcmd:
  - systemctl enable --now ssh || true
EOF

log "Creating cloud-init seed ISO"
xorriso -as mkisofs \
  -output "${SEED_ISO}" \
  -volid cidata \
  -joliet \
  -rock \
  "${SEED_DIR}" >/dev/null 2>&1

log "Importing VM into VirtualBox"
VBoxManage import "${BOX_DIR}/box.ovf" \
  --vsys 0 \
  --vmname "${VM_NAME}" \
  --basefolder "${WORK_DIR}/${VM_NAME}"

log "Configuring VM hardware and NAT networking"
detail "CPUs: ${VM_CPUS}"
detail "Memory: ${VM_MEMORY} MB"
if [[ -n "${SSH_HOST_BIND}" ]]; then
  detail "SSH forward: ${SSH_HOST_BIND}:${SSH_HOST_PORT} -> guest:22"
  detail "HTTP forward: ${SSH_HOST_BIND}:${HTTP_HOST_PORT} -> guest:80"
else
  detail "SSH forward: all host interfaces:${SSH_HOST_PORT} -> guest:22"
  detail "HTTP forward: all host interfaces:${HTTP_HOST_PORT} -> guest:80"
fi
VBoxManage modifyvm "${VM_NAME}" \
  --cpus "${VM_CPUS}" \
  --memory "${VM_MEMORY}" \
  --nic1 nat \
  --nictype1 82540EM \
  --cableconnected1 on

log "Attaching cloud-init seed ISO"
VBoxManage storagectl "${VM_NAME}" --name "Seed" --add ide --controller PIIX4
VBoxManage storageattach "${VM_NAME}" \
  --storagectl "Seed" \
  --port 0 \
  --device 0 \
  --type dvddrive \
  --medium "${SEED_ISO}"

VBoxManage modifyvm "${VM_NAME}" --natpf1 delete guestssh >/dev/null 2>&1 || true
VBoxManage modifyvm "${VM_NAME}" --natpf1 "guestssh,tcp,${SSH_HOST_BIND},${SSH_HOST_PORT},,22"
VBoxManage modifyvm "${VM_NAME}" --natpf1 delete guesthttp >/dev/null 2>&1 || true
VBoxManage modifyvm "${VM_NAME}" --natpf1 "guesthttp,tcp,${SSH_HOST_BIND},${HTTP_HOST_PORT},,80"

log "Starting VM headless"
VBoxManage startvm "${VM_NAME}" --type headless
