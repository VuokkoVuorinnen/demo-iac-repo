#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TOFU_DIR="${ROOT_DIR}/terraform"
ANSIBLE_DIR="${ROOT_DIR}/ansible"
INVENTORY_DIR="${ANSIBLE_DIR}/inventory"
INVENTORY_FILE="${ANSIBLE_DIR}/inventory/hosts.ini"
DEFAULT_BOX_URL="https://vagrantcloud.com/cloud-image/boxes/ubuntu-24.04/versions/20260323.0.0/providers/virtualbox/amd64/vagrant.box"
DEFAULT_BOX_PATH="${ROOT_DIR}/.cache/ubuntu-24.04-virtualbox-amd64.box"
DEFAULT_DEMO_KEY="${ROOT_DIR}/.demo-ssh/id_ed25519"

log() {
  printf '\n==> %s\n' "$*"
}

detail() {
  printf '    %s\n' "$*"
}

require_command() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "Missing required command: $1" >&2
    exit 1
  fi
}

require_var() {
  if [[ -z "${!1:-}" ]]; then
    echo "Missing required environment variable: $1" >&2
    exit 1
  fi
}

setup_ssh_key_defaults() {
  if [[ -n "${SSH_PRIVATE_KEY_PATH:-}" && -n "${TF_VAR_ssh_public_key:-}" ]]; then
    detail "Using SSH key from SSH_PRIVATE_KEY_PATH and TF_VAR_ssh_public_key."
    return 0
  fi

  if [[ -f "${HOME}/.ssh/id_ed25519" && -f "${HOME}/.ssh/id_ed25519.pub" ]]; then
    export SSH_PRIVATE_KEY_PATH="${SSH_PRIVATE_KEY_PATH:-${HOME}/.ssh/id_ed25519}"
    export TF_VAR_ssh_public_key="${TF_VAR_ssh_public_key:-$(<"${HOME}/.ssh/id_ed25519.pub")}"
    detail "Using existing SSH key: ${SSH_PRIVATE_KEY_PATH}"
    return 0
  fi

  require_command ssh-keygen
  mkdir -p "$(dirname "${DEFAULT_DEMO_KEY}")"
  if [[ ! -f "${DEFAULT_DEMO_KEY}" ]]; then
    detail "No default SSH key found; generating demo-only key at ${DEFAULT_DEMO_KEY}"
    ssh-keygen -t ed25519 -N "" -f "${DEFAULT_DEMO_KEY}" -C "demo-iac-repo" >/dev/null
  fi

  export SSH_PRIVATE_KEY_PATH="${SSH_PRIVATE_KEY_PATH:-${DEFAULT_DEMO_KEY}}"
  export TF_VAR_ssh_public_key="${TF_VAR_ssh_public_key:-$(<"${DEFAULT_DEMO_KEY}.pub")}"
}

setup_base_image_default() {
  local box_url="${VAGRANT_BOX_URL:-${DEFAULT_BOX_URL}}"

  if [[ -n "${TF_VAR_base_image:-}" ]]; then
    detail "Using TF_VAR_base_image=${TF_VAR_base_image}"
    return 0
  fi

  require_command curl
  mkdir -p "$(dirname "${DEFAULT_BOX_PATH}")"
  if [[ ! -f "${DEFAULT_BOX_PATH}" ]]; then
    detail "Downloading Ubuntu 24.04 VirtualBox Vagrant box."
    detail "Source: ${box_url}"
    detail "Target: ${DEFAULT_BOX_PATH}"
    curl -L --fail --show-error --progress-bar "${box_url}" -o "${DEFAULT_BOX_PATH}"
  else
    detail "Using cached Vagrant box: ${DEFAULT_BOX_PATH}"
  fi

  export TF_VAR_base_image="${DEFAULT_BOX_PATH}"
}

is_wsl() {
  [[ -n "${WSL_INTEROP:-}" ]] || grep -qiE "(microsoft|wsl)" /proc/version 2>/dev/null
}

windows_host_ip_from_wsl() {
  awk '/^nameserver[[:space:]]+/ { print $2; exit }' /etc/resolv.conf
}

setup_ssh_host_defaults() {
  if [[ -n "${TF_VAR_ssh_host:-}" || -n "${TF_VAR_ssh_host_bind:-}" ]]; then
    detail "Using SSH host settings from TF_VAR_ssh_host/TF_VAR_ssh_host_bind."
    return 0
  fi

  if is_wsl; then
    local windows_host_ip
    windows_host_ip="$(windows_host_ip_from_wsl)"
    if [[ -z "${windows_host_ip}" ]]; then
      echo "Could not detect the Windows host IP from /etc/resolv.conf for WSL SSH forwarding." >&2
      exit 1
    fi

    export TF_VAR_ssh_host="${windows_host_ip}"
    export TF_VAR_ssh_host_bind=""
    detail "Detected WSL; SSH will connect through Windows host ${TF_VAR_ssh_host}."
    detail "VirtualBox SSH forwarding will listen on all Windows host interfaces."
    return 0
  fi

  export TF_VAR_ssh_host="127.0.0.1"
  export TF_VAR_ssh_host_bind="127.0.0.1"
}

validate_vagrant_box() {
  local box_file="$1"

  if [[ "${box_file}" == *"://"* ]]; then
    return 0
  fi

  detail "Validating Vagrant box archive contents."
  if ! tar -tzf "${box_file}" box.ovf box.vmdk metadata.json Vagrantfile >/dev/null 2>&1; then
    echo "Base image must be a VirtualBox Vagrant .box archive containing box.ovf, box.vmdk, metadata.json, and Vagrantfile." >&2
    echo "Current value: ${box_file}" >&2
    exit 1
  fi
}

check_virtualbox_ready() {
  local vbox_output

  log "Checking VirtualBox host readiness"
  if ! vbox_output="$(VBoxManage --version 2>&1)"; then
    echo "VirtualBox is installed, but VBoxManage is not usable:" >&2
    echo "${vbox_output}" >&2
    exit 1
  fi

  if grep -qi "You will not be able to start VMs" <<<"${vbox_output}"; then
    echo "VirtualBox is installed, but it cannot start VMs on this host:" >&2
    echo "${vbox_output}" >&2
    echo "Fix the VirtualBox kernel driver before running deployment again." >&2
    exit 1
  fi

  detail "VBoxManage version: ${vbox_output}"
}

ensure_ansible_collection() {
  log "Checking Ansible collection dependencies"
  if ansible-galaxy collection list community.general >/dev/null 2>&1; then
    detail "community.general is already installed."
    return 0
  fi

  detail "Installing community.general."
  ansible-galaxy collection install community.general
}

wait_for_ssh() {
  local host="$1"
  local port="$2"
  local key_file="$3"
  local user="$4"
  local attempt

  log "Waiting for SSH on ${user}@${host}:${port}"
  for attempt in $(seq 1 60); do
    detail "SSH probe ${attempt}/60"
    if ssh \
      -i "${key_file}" \
      -o BatchMode=yes \
      -o ConnectTimeout=5 \
      -o StrictHostKeyChecking=no \
      -o UserKnownHostsFile=/dev/null \
      -p "${port}" \
      "${user}@${host}" true >/dev/null 2>&1; then
      detail "SSH is reachable."
      return 0
    fi
    sleep 5
  done

  echo "Timed out waiting for SSH" >&2
  exit 1
}

require_command tofu
require_command ansible-playbook
require_command ansible-galaxy
require_command VBoxManage
require_command ssh
require_command tar
require_command xorriso

log "Preparing deployment inputs"
setup_ssh_key_defaults
setup_base_image_default
setup_ssh_host_defaults

require_var TF_VAR_base_image
require_var TF_VAR_ssh_public_key
require_var SSH_PRIVATE_KEY_PATH

if [[ "${TF_VAR_base_image}" != *"://"* && ! -f "${TF_VAR_base_image}" ]]; then
  echo "Base image not found: ${TF_VAR_base_image}" >&2
  exit 1
fi
validate_vagrant_box "${TF_VAR_base_image}"

if [[ ! -f "${SSH_PRIVATE_KEY_PATH}" ]]; then
  echo "SSH private key not found: ${SSH_PRIVATE_KEY_PATH}" >&2
  exit 1
fi

check_virtualbox_ready
ensure_ansible_collection

log "Initializing OpenTofu"
tofu -chdir="${TOFU_DIR}" init

log "Provisioning VirtualBox VM with OpenTofu"
tofu -chdir="${TOFU_DIR}" apply -auto-approve

SSH_HOST="$(tofu -chdir="${TOFU_DIR}" output -raw ssh_host)"
SSH_PORT="$(tofu -chdir="${TOFU_DIR}" output -raw ssh_port)"
SSH_USER="$(tofu -chdir="${TOFU_DIR}" output -raw ssh_user)"

detail "SSH host: ${SSH_HOST}"
detail "SSH port: ${SSH_PORT}"
detail "SSH user: ${SSH_USER}"

log "Writing Ansible inventory"
mkdir -p "${INVENTORY_DIR}"
cat >"${INVENTORY_FILE}" <<EOF
[lamp]
demo ansible_host=${SSH_HOST} ansible_port=${SSH_PORT} ansible_user=${SSH_USER} ansible_ssh_private_key_file=${SSH_PRIVATE_KEY_PATH} ansible_ssh_common_args='-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null'
EOF
detail "Inventory file: ${INVENTORY_FILE}"

wait_for_ssh "${SSH_HOST}" "${SSH_PORT}" "${SSH_PRIVATE_KEY_PATH}" "${SSH_USER}"

log "Running Ansible LAMP playbook"
ansible-playbook -i "${INVENTORY_FILE}" "${ANSIBLE_DIR}/playbook.yml"

log "Deployment complete"
detail "SSH: ssh -i ${SSH_PRIVATE_KEY_PATH} -p ${SSH_PORT} ${SSH_USER}@${SSH_HOST}"
