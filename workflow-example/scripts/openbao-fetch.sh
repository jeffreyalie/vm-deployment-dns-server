#!/usr/bin/env bash
# Logs in to OpenBao (AppRole), installs the Ansible SSH key, and exports the
# secrets stored in OpenBao as environment variables for later GHA steps.
#
# Required env : VAULT_ADDR, VAULT_ROLE_ID, VAULT_SECRET_ID
# Optional env : OPENBAO_MOUNT        (default: homelab, KV v2)
#                OPENBAO_SECRET_PATHS (default: "dns stork")
#                OPENBAO_SSH_PATH     (default: ansible, field ssh_private_key)
#
# Every key inside each secret path is exported as an env var with the same
# name (e.g. BIND_ANSIBLE_TSIG_SECRET), masked in the logs. A missing path is
# only a warning; Ansible asserts on the values it needs.
set -euo pipefail

: "${VAULT_ADDR:?VAULT_ADDR is required}"
: "${VAULT_ROLE_ID:?VAULT_ROLE_ID is required}"
: "${VAULT_SECRET_ID:?VAULT_SECRET_ID is required}"

MOUNT="${OPENBAO_MOUNT:-homelab}"
SECRET_PATHS="${OPENBAO_SECRET_PATHS:-dns stork}"
SSH_PATH="${OPENBAO_SSH_PATH:-ansible}"

tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT

VAULT_TOKEN=$(curl -fsSk -X POST "${VAULT_ADDR}/v1/auth/approle/login" \
  -H "Content-Type: application/json" \
  -d "{\"role_id\":\"${VAULT_ROLE_ID}\",\"secret_id\":\"${VAULT_SECRET_ID}\"}" \
  | jq -r '.auth.client_token // empty')
[ -n "$VAULT_TOKEN" ] || { echo "OpenBao login failed"; exit 1; }
echo "::add-mask::$VAULT_TOKEN"

# --- Ansible SSH private key
mkdir -p ~/.ssh
chmod 700 ~/.ssh
curl -fsSk -H "X-Vault-Token: ${VAULT_TOKEN}" \
  "${VAULT_ADDR}/v1/${MOUNT}/data/${SSH_PATH}" \
  | jq -er '.data.data.ssh_private_key' > ~/.ssh/id_ed25519
chmod 600 ~/.ssh/id_ed25519
[ -s ~/.ssh/id_ed25519 ] || { echo "ERROR: empty ssh_private_key"; exit 1; }
echo "Ansible SSH private key fetched successfully"

# --- DNS / Stork secrets -> env vars
for p in $SECRET_PATHS; do
  code=$(curl -sSk -o "$tmp" -w '%{http_code}' \
    -H "X-Vault-Token: ${VAULT_TOKEN}" \
    "${VAULT_ADDR}/v1/${MOUNT}/data/${p}")
  case "$code" in
    200)
      while IFS='=' read -r k v; do
        [ -n "$k" ] || continue
        echo "::add-mask::$v"
        if [ -n "${GITHUB_ENV:-}" ]; then
          echo "${k}=${v}" >> "$GITHUB_ENV"
        else
          export "${k}=${v}"
        fi
      done < <(jq -r '.data.data | to_entries[] | "\(.key)=\(.value)"' "$tmp")
      echo "Fetched secret ${MOUNT}/${p}"
      ;;
    404) echo "WARNING: secret ${MOUNT}/${p} not found - skipping" ;;
    *)   echo "ERROR: fetching ${MOUNT}/${p} returned HTTP ${code}"; exit 1 ;;
  esac
done
