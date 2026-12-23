#!/usr/bin/env bash
# logs.sh - Affiche les journaux expurgés (sans données sensibles).
# Supprime les adresses IP complètes, clés, empreintes et identifiants.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
for c in "$SCRIPT_DIR/../common.sh" "/usr/local/sbin/vps-tunnel/common.sh"; do
  [ -f "$c" ] && { . "$c"; break; }
done

LINES="${1:-50}"

sanitize() {
  # Anonymise les éléments potentiellement sensibles :
  sed -E \
    -e 's/([0-9]{1,3}\.){3}[0-9]{1,3}/<IP>/g' \
    -e 's/(ssh-[a-zA-Z0-9]+ [A-Za-z0-9+\/]{10,}={0,2})/<KEY>/g' \
    -e 's/(SHA256:[A-Za-z0-9+\/]+=)/<FP>/g' \
    -e 's/(ecdsa-sha2-[a-z0-9-]+ [A-Za-z0-9+\/]+={0,2})/<HOSTKEY>/g'
}

info "Journal du service (expurgé) :"
if [ -f "$LOG_DIR/vps-tunnel.log" ]; then
  tail -n "$LINES" "$LOG_DIR/vps-tunnel.log" | sanitize
else
  warn "Pas de journal applicatif."
fi

info "Journal système auth (expurgé, $LINES dernières lignes) :"
if [ -f /var/log/auth.log ]; then
  tail -n "$LINES" /var/log/auth.log | grep -iE 'sshd|vps-tunnel' | sanitize
elif command -v journalctl >/dev/null 2>&1; then
  journalctl -u ssh -u sshd -n "$LINES" --no-pager 2>/dev/null | sanitize
else
  warn "Source de journal système introuvable."
fi
