#!/usr/bin/env bash
# backup.sh - Sauvegarde l'état complet du tunnel (config + comptes + clés publiques).
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
for c in "$SCRIPT_DIR/../common.sh" "/usr/local/sbin/vps-tunnel/common.sh"; do
  [ -f "$c" ] && { . "$c"; break; }
done

require_root
mkdir -p "$BACKUP_ROOT"
TS="$(date +%Y%m%d-%H%M%S)"
DEST="$BACKUP_ROOT/snapshot-$TS"
mkdir -p "$DEST"

info "Sauvegarde dans $DEST ..."
backup_file /etc/ssh/sshd_config
[ -f "$SSHD_DROPIN" ] && cp -a "$SSHD_DROPIN" "$DEST/" 2>/dev/null
[ -f "$SETTINGS_FILE" ] && cp -a "$SETTINGS_FILE" "$DEST/" 2>/dev/null
[ -f "$ACCOUNTS_FILE" ] && cp -a "$ACCOUNTS_FILE" "$DEST/" 2>/dev/null

# Clés publiques des utilisateurs de tunnel (authorized_keys uniquement, pas de privées)
mkdir -p "$DEST/authorized_keys"
if [ -f "$ACCOUNTS_FILE" ]; then
  while IFS='|' read -r u _; do
    [ -n "$u" ] && [ -f "/home/$u/.ssh/authorized_keys" ] && cp "/home/$u/.ssh/authorized_keys" "$DEST/authorized_keys/$u" 2>/dev/null
  done < "$ACCOUNTS_FILE"
fi

# Unité systemd UDPGW si présente
[ -f /etc/systemd/system/udpgw.service ] && cp -a /etc/systemd/system/udpgw.service "$DEST/" 2>/dev/null

echo "$TS" > "$DEST/SNAPSHOT"
info "Sauvegarde terminée : $DEST"
echo "$DEST"
log_to_file "backup $DEST"
