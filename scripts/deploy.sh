#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TOFU_DIR="${ROOT_DIR}/terraform"
ANSIBLE_DIR="${ROOT_DIR}/ansible"
INVENTORY_FILE="${ANSIBLE_DIR}/inventory/hosts.ini"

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

wait_for_ssh() {
  local host="$1"
  local port="$2"
  local key_file="$3"
  local user="$4"

  echo "Waiting for SSH on ${host}:${port}..."
  for _ in $(seq 1 60); do
    if ssh \
      -i "${key_file}" \
      -o BatchMode=yes \
      -o ConnectTimeout=5 \
      -o StrictHostKeyChecking=no \
      -o UserKnownHostsFile=/dev/null \
      -p "${port}" \
      "${user}@${host}" true >/dev/null 2>&1; then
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
require_command ssh

require_var TF_VAR_base_image
require_var TF_VAR_ssh_public_key
require_var SSH_PRIVATE_KEY_PATH

if [[ ! -f "${SSH_PRIVATE_KEY_PATH}" ]]; then
  echo "SSH private key not found: ${SSH_PRIVATE_KEY_PATH}" >&2
  exit 1
fi

tofu -chdir="${TOFU_DIR}" init
tofu -chdir="${TOFU_DIR}" apply -auto-approve

SSH_HOST="$(tofu -chdir="${TOFU_DIR}" output -raw ssh_host)"
SSH_PORT="$(tofu -chdir="${TOFU_DIR}" output -raw ssh_port)"
SSH_USER="$(tofu -chdir="${TOFU_DIR}" output -raw ssh_user)"

cat >"${INVENTORY_FILE}" <<EOF
[lamp]
demo ansible_host=${SSH_HOST} ansible_port=${SSH_PORT} ansible_user=${SSH_USER} ansible_ssh_private_key_file=${SSH_PRIVATE_KEY_PATH} ansible_ssh_common_args='-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null'
EOF

wait_for_ssh "${SSH_HOST}" "${SSH_PORT}" "${SSH_PRIVATE_KEY_PATH}" "${SSH_USER}"

ansible-galaxy collection install community.general >/dev/null
ansible-playbook -i "${INVENTORY_FILE}" "${ANSIBLE_DIR}/playbook.yml"

echo "Deployment complete. Access the VM over forwarded SSH at ${SSH_HOST}:${SSH_PORT}."
