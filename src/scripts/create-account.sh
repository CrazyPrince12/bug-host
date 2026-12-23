#!/usr/bin/env bash
# create-account.sh - Crée un compte de tunnel et l'autorise dans sshd.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
for c in "$SCRIPT_DIR/../common.sh" "/usr/local/sbin/vps-tunnel/common.sh"; do
  [ -f "$c" ] && { . "$c"; break; }
done

require_root

USER_NAME=""
PUBKEY=""
ADD_TO_SSHD=1

# Args simples : --user <nom> --key <pubkey>
while [ $# -gt 0 ]; do
  case "$1" in
    --user) USER_NAME="$2"; shift 2 ;;
    --key) PUBKEY="$2"; shift 2 ;;
    --no-sshd) ADD_TO_SSHD=0; shift ;;
    *) warn "Argument ignoré : $1"; shift ;;
  esac
done

if [ -z "$USER_NAME" ]; then
  USER_NAME="$(prompt_input "Nom du nouvel utilisateur de tunnel" "")"
fi
until [[ "$USER_NAME" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]]; do
  warn "Nom d'utilisateur invalide (lettres/minuscules, chiffres, _-)."
  USER_NAME="$(prompt_input "Nom du nouvel utilisateur" "")"
done

if ! id "$USER_NAME" >/dev/null 2>&1; then
  useradd -m -s /bin/bash "$USER_NAME"
  info "Utilisateur $USER_NAME créé."
else
  info "Utilisateur $USER_NAME existe déjà."
fi

mkdir -p "/home/$USER_NAME/.ssh"
chmod 700 "/home/$USER_NAME/.ssh"
touch "/home/$USER_NAME/.ssh/authorized_keys"
chmod 600 "/home/$USER_NAME/.ssh/authorized_keys"
chown -R "$USER_NAME:$USER_NAME" "/home/$USER_NAME/.ssh"

if [ -z "$PUBKEY" ]; then
  info "Colle la clé publique SSH du client (ou laisse vide pour plus tard) :"
  PUBKEY="$(prompt_input "Clé publique" "")"
fi
if [ -n "$PUBKEY" ]; then
  if ! grep -qxF "$PUBKEY" "/home/$USER_NAME/.ssh/authorized_keys"; then
    echo "$PUBKEY" >> "/home/$USER_NAME/.ssh/authorized_keys"
    info "Clé ajoutée pour $USER_NAME."
  else
    info "Clé déjà présente."
  fi
fi

# Ajout dans AllowUsers du drop-in sshd
if [ "$ADD_TO_SSHD" -eq 1 ] && [ -f "$SSHD_DROPIN" ]; then
  if ! grep -q "^AllowUsers" "$SSHD_DROPIN"; then
    echo "AllowUsers $USER_NAME" >> "$SSHD_DROPIN"
  elif ! grep -q "AllowUsers.*\b$USER_NAME\b" "$SSHD_DROPIN"; then
    sed -i "s/^AllowUsers \(.*\)/AllowUsers \1 $USER_NAME/" "$SSHD_DROPIN"
  fi
  info "Utilisateur $USER_NAME autorisé dans $SSHD_DROPIN"
fi

# Registre des comptes
mkdir -p "$(dirname "$ACCOUNTS_FILE")"
echo "$USER_NAME|$(date -Iseconds)" >> "$ACCOUNTS_FILE"
chmod 0640 "$ACCOUNTS_FILE" 2>/dev/null || true

# Rechargement sshd
if prompt_yesno "Recharger sshd pour appliquer ?" y; then
  systemctl reload ssh 2>/dev/null || systemctl reload sshd 2>/dev/null || service ssh reload 2>/dev/null || warn "Rechargement manuel requis."
fi

info "Compte $USER_NAME prêt."
log_to_file "create-account $USER_NAME"
