#!/usr/bin/env bash
# restore.sh - Restaure une sauvegarde (procédure de retour arrière).
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
for c in "$SCRIPT_DIR/../common.sh" "/usr/local/sbin/vps-tunnel/common.sh"; do
  [ -f "$c" ] && { . "$c"; break; }
done

require_root

echo "Sauvegardes disponibles :"
mapfile -t SNAPS < <(ls -1dt "$BACKUP_ROOT"/snapshot-* 2>/dev/null)
if [ "${#SNAPS[@]}" -eq 0 ]; then
  die "Aucune sauvegarde trouvée dans $BACKUP_ROOT"
fi
for i in "${!SNAPS[@]}"; do
  printf '  %s) %s\n' "$((i+1))" "$(basename "${SNAPS[$i]}")"
done

CHOICE=""
if [ $# -gt 0 ]; then CHOICE="$1"; else CHOICE="$(prompt_input "Numéro de la sauvegarde à restaurer" "1")"; fi
IDX="$((CHOICE-1))"
[ -z "${SNAPS[$IDX]:-}" ] && die "Sélection invalide."

SNAP="${SNAPS[$IDX]}"
info "Restauration depuis $SNAP"

if ! prompt_yesno "Confirmer la restauration (écrasera la config actuelle) ?" n; then
  info "Restauration annulée."
  exit 0
fi

# sshd drop-in
if [ -f "$SNAP/10-vps-tunnel.conf" ]; then
  backup_file "$SSHD_DROPIN"
  cp -a "$SNAP/10-vps-tunnel.conf" "$SSHD_DROPIN"
  info "Drop-in sshd restauré."
fi
if [ -f "$SNAP/sshd_config" ]; then
  backup_file /etc/ssh/sshd_config
  cp -a "$SNAP/sshd_config" /etc/ssh/sshd_config
  info "sshd_config restauré."
fi
[ -f "$SNAP/settings.conf" ] && cp -a "$SNAP/settings.conf" "$SETTINGS_FILE"
[ -f "$SNAP/accounts.list" ] && cp -a "$SNAP/accounts.list" "$ACCOUNTS_FILE"
[ -f "$SNAP/udpgw.service" ] && cp -a "$SNAP/udpgw.service" /etc/systemd/system/udpgw.service

# Clés publiques
if [ -d "$SNAP/authorized_keys" ]; then
  for f in "$SNAP/authorized_keys"/*; do
    u="$(basename "$f")"
    [ -d "/home/$u" ] && cp -a "$f" "/home/$u/.ssh/authorized_keys" && chown "$u:$u" "/home/$u/.ssh/authorized_keys"
  done
  info "Clés publiques restaurées."
fi

if sshd -t 2>/dev/null; then
  systemctl reload ssh 2>/dev/null || systemctl reload sshd 2>/dev/null || service ssh reload 2>/dev/null
  info "Configuration rechargée."
else
  warn "La config restaurée échoue à sshd -t. Vérifie manuellement avant reload."
fi
info "Restauration terminée."
log_to_file "restore $SNAP"
