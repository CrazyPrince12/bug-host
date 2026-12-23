#!/usr/bin/env bash
# update.sh - Met à jour les scripts depuis le dépôt Git (idempotent).
# Ne touche PAS à la configuration sshd ni aux comptes existants.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
for c in "$SCRIPT_DIR/../common.sh" "/usr/local/sbin/vps-tunnel/common.sh"; do
  [ -f "$c" ] && { . "$c"; break; }
done

require_root

REPO_RAW="${REPO_RAW:-https://raw.githubusercontent.com/CrazyPrince12/bug-host/main}"

if ! prompt_yesno "Mettre à jour les scripts depuis $REPO_RAW ?" y; then
  info "Mise à jour annulée."
  exit 0
fi

backup_file "$INSTALL_PREFIX/common.sh"
for s in menu create-account revoke-account status logs diagnose backup restore update udpgw tunnel-shell; do
  f="$INSTALL_PREFIX/scripts/$s.sh"
  backup_file "$f"
  if curl -fsSL "$REPO_RAW/scripts/$s.sh" -o "$f" 2>/dev/null; then
    chmod 0755 "$f"
    info "Mis à jour : $s.sh"
  fi
done
if curl -fsSL "$REPO_RAW/common.sh" -o "$INSTALL_PREFIX/common.sh" 2>/dev/null; then
  chmod 0755 "$INSTALL_PREFIX/common.sh"
fi

# Met à jour le numéro de version dans le marqueur
[ -f "$MARKER_FILE" ] && echo "$VPS_TUNNEL_VERSION|$(date -Iseconds)" > "$MARKER_FILE"
info "Mise à jour terminée. Les comptes et la config sshd sont inchangés."
log_to_file "update"
