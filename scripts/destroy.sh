#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TOFU_DIR="${ROOT_DIR}/terraform"
INVENTORY_FILE="${ROOT_DIR}/ansible/inventory/hosts.ini"

if command -v tofu >/dev/null 2>&1; then
  tofu -chdir="${TOFU_DIR}" destroy -auto-approve
else
  echo "OpenTofu is not installed; skipping destroy." >&2
fi

rm -f "${INVENTORY_FILE}"
