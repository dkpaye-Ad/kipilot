#!/usr/bin/env bash
set -uo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
NC='\033[0m'

# --- Détection automatique du fichier config.json ---
find_config() {
  if [[ -n "${COPILOT_HOME:-}" && -f "${COPILOT_HOME}/config.json" ]]; then
    echo "${COPILOT_HOME}/config.json"; return 0
  fi
  if [[ -f "$HOME/.copilot/config.json" ]]; then
    echo "$HOME/.copilot/config.json"; return 0
  fi
  local f
  for f in /root/.copilot/config.json /home/*/.copilot/config.json; do
    [[ -f "$f" ]] && { echo "$f"; return 0; }
  done
  f=$(find / -xdev -maxdepth 6 -path "*/.copilot/config.json" 2>/dev/null | head -n1)
  [[ -n "$f" ]] && { echo "$f"; return 0; }
  return 1
}

CONFIG=$(find_config) || { echo "Aucun fichier .copilot/config.json trouvé sur cette machine." >&2; exit 1; }
echo "Fichier config détecté : $CONFIG" >&2

LOGINS=$(grep -v '^\s*//' "$CONFIG" | jq -r '.authTokens // {} | keys[]' 2>/dev/null \
  | sed 's#^https://github.com:##; s#:github$##' | sort -u)

if [[ -z "$LOGINS" ]]; then
  echo "Aucun compte connecté trouvé dans $CONFIG" >&2
  exit 1
fi

BEST_LOGIN=""
BEST_PCT=101

while IFS= read -r login; do
  TOKEN=$(grep -v '^\s*//' "$CONFIG" \
    | jq -r --arg k "https://github.com:${login}:github" '.authTokens[$k].token // empty' 2>/dev/null)
  [[ -z "$TOKEN" ]] && continue

  R=$(curl -fsS \
    -H "Authorization: token $TOKEN" \
    -H "Accept: application/vnd.github+json" \
    -H "Copilot-Integration-Id: copilot-cli" \
    -H "X-GitHub-Api-Version: 2025-04-01" \
    https://api.github.com/copilot_internal/user 2>/dev/null)
  [[ -z "$R" ]] && continue

  PCT=$(echo "$R" | jq -r '
    if .quota_snapshots.chat != null then
      (100 - .quota_snapshots.chat.percent_remaining) | floor
    else empty end' 2>/dev/null)

  [[ -z "$PCT" || ! "$PCT" =~ ^[0-9]+$ ]] && continue

  if (( PCT >= 100 )); then
    echo -e "  ${RED}$login : ${PCT}% utilisé${NC}" >&2
  else
    echo "  $login : ${PCT}% utilisé" >&2
  fi

  if (( PCT < BEST_PCT )); then
    BEST_PCT=$PCT
    BEST_LOGIN=$login
  fi
done <<< "$LOGINS"

if [[ -z "$BEST_LOGIN" ]]; then
  echo "Aucun compte disponible : impossible de lire le quota." >&2
  exit 2
fi

if (( BEST_PCT >= 100 )); then
  echo -e "${RED}Tous les comptes sont à 100% (ou plus) utilisé. Aucun compte disponible.${NC}" >&2
  exit 3
fi

echo "Compte retenu : $BEST_LOGIN (${BEST_PCT}% utilisé)"

# --- Bascule par modification directe de lastLoggedInUser ---
TMP=$(mktemp)
cp "$CONFIG" "${CONFIG}.bak.$(date +%s)"

HEADER=$(grep '^\s*//' "$CONFIG" || true)
{
  [[ -n "$HEADER" ]] && echo "$HEADER"
  grep -v '^\s*//' "$CONFIG" | jq --arg login "$BEST_LOGIN" '
    .lastLoggedInUser = {"host": "https://github.com", "login": $login}
  '
} > "$TMP"

mv "$TMP" "$CONFIG"
echo -e "${GREEN}lastLoggedInUser basculé vers $BEST_LOGIN.${NC}"

# --- Relance Copilot CLI en reprenant la session ---
exec copilot --resume
