#!/usr/bin/env bash
# status.sh - Affiche l'état du service de tunnel.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
for c in "$SCRIPT_DIR/../common.sh" "/usr/local/sbin/vps-tunnel/common.sh"; do
  [ -f "$c" ] && { . "$c"; break; }
done

echo "${C_BOLD}=== État du serveur de tunnel ===${C_RESET}"

if is_installed; then
  info "Installé : oui ($(cat "$MARKER_FILE" 2>/dev/null))"
else
  warn "Installé : non (lance l'installation)."
fi

# sshd
if systemctl is-active --quiet ssh 2>/dev/null || systemctl is-active --quiet sshd 2>/dev/null; then
  info "Service SSH : actif"
else
  warn "Service SSH : inactif ou inconnu"
fi

# Paramètres
if [ -f "$SETTINGS_FILE" ]; then
  echo "--- Paramètres ---"
  grep -v '^#' "$SETTINGS_FILE" | sed 's/^/  /'
fi

# Ports en écoute (ssh)
echo "--- Ports SSH en écoute ---"
ss -tlnp 2>/dev/null | grep -E ':22|:ssh' || netstat -tlnp 2>/dev/null | grep -E ':22|:ssh' || warn "ss/netstat indisponibles"

# Comptes
echo "--- Comptes de tunnel ---"
if [ -f "$ACCOUNTS_FILE" ]; then
  while IFS='|' read -r u d; do
    [ -n "$u" ] && printf '  %s (créé %s)\n' "$u" "$d"
  done < "$ACCOUNTS_FILE"
else
  info "Aucun compte enregistré."
fi

# UDPGW
if [ -f "$SETTINGS_FILE" ] && grep -q 'UDPGW_ENABLED="1"' "$SETTINGS_FILE"; then
  if systemctl is-active --quiet udpgw 2>/dev/null; then
    info "UDPGW : actif"
  else
    warn "UDPGW : configuré mais inactif"
  fi
fi

# État du pare-feu
if command -v ufw >/dev/null 2>&1; then
  echo "--- Pare-feu UFW ---"
  ufw status 2>/dev/null | sed 's/^/  /'
fi
