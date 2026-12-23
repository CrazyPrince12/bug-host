#!/usr/bin/env bash
# uninstall.sh - Désinstallation propre du serveur de tunnel.
#   - sauvegarde automatique avant suppression ;
#   - retire le drop-in sshd, le menu, les scripts et l'utilisateur ;
#   - laisse la configuration d'origine de sshd intacte (sauf si modifiée
#     manuellement). La restauration se fait via 'vps-tunnel' -> Restauration.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
for c in "$SCRIPT_DIR/common.sh" "$SCRIPT_DIR/../common.sh" "/usr/local/sbin/vps-tunnel/common.sh"; do
  [ -f "$c" ] && { . "$c"; break; }
done

require_root

info "=== Désinstallation du serveur de tunnel ==="

if ! prompt_yesno "Confirmer la désinstallation ? (une sauvegarde sera créée)" n; then
  info "Désinstallation annulée."
  exit 0
fi

# 1) Sauvegarde préalable
if [ -x "$INSTALL_PREFIX/scripts/backup.sh" ]; then
  "$INSTALL_PREFIX/scripts/backup.sh" >/dev/null 2>&1 || warn "Sauvegarde préalable impossible."
fi

# 2) UDPGW
if systemctl is-active --quiet udpgw 2>/dev/null; then
  systemctl stop udpgw 2>/dev/null; systemctl disable udpgw 2>/dev/null
fi
rm -f /etc/systemd/system/udpgw.service /usr/local/bin/udpgw
systemctl daemon-reload 2>/dev/null || true

# 3) Retrait du drop-in sshd
backup_file "$SSHD_DROPIN"
rm -f "$SSHD_DROPIN"
info "Drop-in sshd retiré."

# 4) Rechargement sshd
systemctl reload ssh 2>/dev/null || systemctl reload sshd 2>/dev/null || service ssh reload 2>/dev/null || true

# 5) Suppression du menu / scripts / config
rm -f /usr/local/bin/vps-tunnel
rm -rf "$INSTALL_PREFIX"
rm -f "$MARKER_FILE"
# On conserve CONF_DIR et les home des utilisateurs (révocables au cas par cas).
info "Fichiers supprimés : $INSTALL_PREFIX, $MARKER_FILE"
info "Conservés : $CONF_DIR (paramètres), homes des utilisateurs, sauvegardes dans $BACKUP_ROOT."

# 6) Proposition de suppression des comptes
if [ -f "$ACCOUNTS_FILE" ]; then
  while IFS='|' read -r u _; do
    [ -z "$u" ] && continue
    if prompt_yesno "Supprimer le compte $u et son home ?" n; then
      userdel -r "$u" 2>/dev/null && info "Compte $u supprimé." || warn "Suppression de $u impossible."
    fi
  done < "$ACCOUNTS_FILE"
fi
rm -f "$ACCOUNTS_FILE" "$SETTINGS_FILE" 2>/dev/null || true

info "Désinstallation terminée."
log_to_file "uninstall"
