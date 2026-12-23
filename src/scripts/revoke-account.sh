#!/usr/bin/env bash
# revoke-account.sh - Révoque un compte de tunnel (verrouille l'accès).
# Par sécurité : on supprime la clé, on retire l'utilisateur de AllowUsers,
# on ferme ses sessions actives, mais on conserve le répertoire home
# (sauf confirmation explicite de suppression).
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
for c in "$SCRIPT_DIR/../common.sh" "/usr/local/sbin/vps-tunnel/common.sh"; do
  [ -f "$c" ] && { . "$c"; break; }
done

require_root

USER_NAME=""
DELETE_HOME=0
while [ $# -gt 0 ]; do
  case "$1" in
    --user) USER_NAME="$2"; shift 2 ;;
    --delete-home) DELETE_HOME=1; shift ;;
    *) warn "Argument ignoré : $1"; shift ;;
  esac
done

if [ -z "$USER_NAME" ]; then
  USER_NAME="$(prompt_input "Nom du compte a révoquer" "")"
fi

if ! id "$USER_NAME" >/dev/null 2>&1; then
  die "L'utilisateur $USER_NAME n'existe pas."
fi

# Empêche de révoquer l'utilisateur racine ou le système
if [ "$USER_NAME" = "root" ]; then
  die "Révocation de root interdite."
fi

info "Révocation de $USER_NAME..."
# 1) Vide les clés autorisées
: > "/home/$USER_NAME/.ssh/authorized_keys" 2>/dev/null || true
info "Clés SSH révoquées."
# 2) Tue les sessions actives
pkill -KILL -u "$USER_NAME" 2>/dev/null && info "Sessions actives terminées." || info "Aucune session active."
# 3) Retire de AllowUsers
if [ -f "$SSHD_DROPIN" ]; then
  sed -i "s/^AllowUsers \(.*\)$USER_NAME\(.*\)/AllowUsers \1\2/" "$SSHD_DROPIN"
  sed -i '/^AllowUsers[[:space:]]*$/d' "$SSHD_DROPIN"
fi
# 4) Verrouille le compte (mot de passe invalide + shell nologin)
passwd -l "$USER_NAME" 2>/dev/null || true
usermod -s /usr/sbin/nologin "$USER_NAME" 2>/dev/null || true

if [ "$DELETE_HOME" -eq 1 ]; then
  if prompt_yesno "Supprimer définitivement le compte et son home ?" n; then
    userdel -r "$USER_NAME" 2>/dev/null || userdel "$USER_NAME"
    info "Compte $USER_NAME supprimé."
  fi
fi

# Retire du registre
if [ -f "$ACCOUNTS_FILE" ]; then
  sed -i "/^$USER_NAME|/d" "$ACCOUNTS_FILE"
fi

if prompt_yesno "Recharger sshd pour appliquer ?" y; then
  systemctl reload ssh 2>/dev/null || systemctl reload sshd 2>/dev/null || service ssh reload 2>/dev/null || warn "Rechargement manuel requis."
fi

info "Compte $USER_NAME révoqué."
log_to_file "revoke-account $USER_NAME delete_home=$DELETE_HOME"
