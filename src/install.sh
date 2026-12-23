#!/usr/bin/env bash
# install.sh - Installateur du serveur de tunnel SSH auto-hébergé.
#
# Ce script :
#   1. Affiche son empreinte SHA-256 et un rappel d'usage autorisé.
#   2. Demande confirmation AVANT toute modification.
#   3. Vérifie le système (Ubuntu 22.04/24.04, OpenSSH, droits root).
#   4. Sauvegarde toute configuration qu'il va modifier.
#   5. Guide l'administrateur (domaine/DNS, ports, pare-feu, utilisateur,
#      authentification, tests).
#   6. Est idempotent et journalisé.
#
# Aucune commande n'est exécutée sur un serveur distant et aucun secret
# n'est demandé ou stocké dans le dépôt.
#
# Usage (depuis le dépôt Git) :
#   curl -fsSL https://raw.githubusercontent.com/CrazyPrince12/bug-host/main/install.sh | sudo bash
# Options :
#   --print-fingerprint   Affiche l'empreinte et quitte.
#   --show-content        Affiche le contenu du script et quitte.
#   --domain FQDN         Pré-renseigne le domaine (sinon demandé).
#   --ssh-port PORT       Pré-renseigne le port SSH (sinon demandé).
#   --non-interactive     Utilise les valeurs fournies sans demander (pour tests).

set -euo pipefail

SELF="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}")"
REPO_RAW="${REPO_RAW:-https://raw.githubusercontent.com/CrazyPrince12/bug-host/main}"

# --- Chargement de common.sh (développement ou installé) ---
if [ -f "$SELF.common.sh" ]; then
  # shellcheck source=/dev/null
  . "$SELF.common.sh"
elif [ -f "$(dirname "$SELF")/common.sh" ]; then
  # shellcheck source=/dev/null
  . "$(dirname "$SELF")/common.sh"
elif [ -f "/usr/local/sbin/vps-tunnel/common.sh" ]; then
  # shellcheck source=/dev/null
  . "/usr/local/sbin/vps-tunnel/common.sh"
else
  echo "common.sh introuvable aupres de $SELF" >&2
  exit 1
fi

# --- Options ---
PRINT_FP=0
SHOW_CONTENT=0
NON_INTERACTIVE=0
CLI_DOMAIN=""
CLI_PORT=""
for arg in "$@"; do
  case "$arg" in
    --print-fingerprint) PRINT_FP=1 ;;
    --show-content) SHOW_CONTENT=1 ;;
    --non-interactive) NON_INTERACTIVE=1 ;;
    --domain) : ;; # traité ci-dessous
    --ssh-port) : ;;
    --domain=*) CLI_DOMAIN="${arg#*=}" ;;
    --ssh-port=*) CLI_PORT="${arg#*=}" ;;
    -h|--help)
      grep '^#' "$SELF" | sed 's/^# \{0,1\}//' ; exit 0 ;;
    *) warn "Option ignoree : $arg" ;;
  esac
done
# Parse --domain/--ssh-port avec valeur séparée
prev=""
for arg in "$@"; do
  case "$prev" in
    --domain) CLI_DOMAIN="$arg" ;;
    --ssh-port) CLI_PORT="$arg" ;;
  esac
  prev="$arg"
done

notice() {
  cat >&2 <<'EOF'

==============================================================
   SERVEUR DE TUNNEL SSH AUTO-HÉBERGÉ (usage autorisé)
==============================================================
Ce projet déploie un tunnel SSH sur un VPS QUE VOUS contrôlez,
avec VOTRE propre domaine. Il ne contient AUCUNE technique de
contournement, aucun proxy ouvert, aucun domaine tiers, et
n'usurpe aucun en-tête Host/SNI. L'usage doit respecter les
lois et les conditions de vos fournisseurs (VPS, registraire,
opérateur réseau).
==============================================================

EOF
}

main() {
  notice

  local fp; fp="$(gen_fingerprint "$SELF")"
  echo "Empreinte SHA-256 de ce script :" >&2
  echo "  $fp" >&2
  echo "" >&2

  if [ "$PRINT_FP" -eq 1 ]; then
    echo "$fp"
    exit 0
  fi

  if [ "$SHOW_CONTENT" -eq 1 ]; then
    cat "$SELF"
    exit 0
  fi

  echo "Avant toute modification, ce script :" >&2
  echo "  - affiche cette empreinte et demande confirmation ;" >&2
  echo "  - vérifie le système (Ubuntu 22.04/24.04, OpenSSH, root) ;" >&2
  echo "  - sauvegarde toute configuration qu'il va modifier." >&2
  echo "" >&2

  if [ "$NON_INTERACTIVE" -eq 0 ]; then
    if ! prompt_yesno "Voulez-vous afficher le contenu complet du script avant de continuer ?" n; then
      :
    else
      cat "$SELF"
      echo "" >&2
    fi
    if ! prompt_yesno "Confirmez-vous l'installation sur CE serveur (VPS que vous controlez) ?" n; then
      info "Installation annulée par l'administrateur."
      exit 0
    fi
  fi

  require_root

  # --- Vérifications système ---
  step "Vérification du système"
  if ! is_supported_os; then
    warn "Système non reconnu comme Ubuntu 22.04/24.04 : $(detect_os)"
    warn "L'installation peut ne pas fonctionner comme prévu."
    if [ "$NON_INTERACTIVE" -eq 0 ] && ! prompt_yesno "Continuer quand même ?" n; then
      die "Système non pris en charge, arrêt."
    fi
  else
    info "Système compatible : $(detect_os)"
  fi

  if ! command -v sshd >/dev/null 2>&1 && ! [ -x /usr/sbin/sshd ]; then
    if [ "$NON_INTERACTIVE" -eq 0 ] && prompt_yesno "OpenSSH-server n'est pas installé. L'installer maintenant ?" y; then
      apt-get update -y && apt-get install -y openssh-server
    else
      die "OpenSSH-server requis."
    fi
  fi
  info "OpenSSH détecté : $(sshd -V 2>&1 | head -1 || dpkg -l openssh-server 2>/dev/null | awk '/openssh-server/{print $3}')"

  # --- Assistant de configuration ---
  step "Configuration du tunnel"
  local DOMAIN SSH_PORT TUNNEL_USER AUTH_METHOD PASSWORD_AUTH UFW_ENABLE UDPGW_ENABLE
  DOMAIN="$CLI_DOMAIN"
  SSH_PORT="$CLI_PORT"

  if [ -z "$DOMAIN" ]; then
    DOMAIN="$(prompt_input "Nom de domaine complet que vous controlez (ex: tunnel.example.com)" "")"
  fi
  until is_valid_fqdn "$DOMAIN"; do
    warn "Domaine invalide. Exemple attendu : tunnel.example.com"
    DOMAIN="$(prompt_input "Nom de domaine complet" "")"
  done
  info "Domaine : $DOMAIN"

  if [ -z "$SSH_PORT" ]; then
    SSH_PORT="$(prompt_input "Port d'ecoute SSH (1-65535, defaut 22)" "22")"
  fi
  until is_valid_port "$SSH_PORT"; do
    warn "Port invalide."
    SSH_PORT="$(prompt_input "Port d'ecoute SSH" "22")"
  done
  # Rappel explicite : 80 n'est PAS un port SSH standard.
  if [ "$SSH_PORT" -eq 80 ]; then
    warn "Le port 80 est le port HTTP standard, PAS un port SSH."
    warn "L'utiliser pour SSH est déconseillé et source de confusion."
    if [ "$NON_INTERACTIVE" -eq 0 ] && ! prompt_yesno "Voulez-vous vraiment utiliser le port 80 pour SSH ?" n; then
      SSH_PORT="$(prompt_input "Port d'ecoute SSH" "22")"
      until is_valid_port "$SSH_PORT"; do SSH_PORT="$(prompt_input "Port d'ecoute SSH" "22")"; done
    fi
  fi
  info "Port SSH : $SSH_PORT"

  TUNNEL_USER="$(prompt_input "Nom de l'utilisateur dedie au tunnel" "tunnel")"
  [ "$NON_INTERACTIVE" -eq 1 ] && TUNNEL_USER="${TUNNEL_USER:-tunnel}"
  AUTH_METHOD="$(prompt_input "Methode d'authentification (key|password) [key recommande]" "key")"
  [ "$NON_INTERACTIVE" -eq 1 ] && AUTH_METHOD="${AUTH_METHOD:-key}"
  case "$AUTH_METHOD" in
    key|KEY|cle|clé|CLE) AUTH_METHOD="key"; PASSWORD_AUTH="no" ;;
    password|PASSWORD|motdepasse) AUTH_METHOD="password"; PASSWORD_AUTH="yes" ;;
    *) warn "Méthode inconnue, utilisation de 'key'."; AUTH_METHOD="key"; PASSWORD_AUTH="no" ;;
  esac
  info "Authentification : $AUTH_METHOD"

  UFW_ENABLE=0
  if command -v ufw >/dev/null 2>&1; then
    if [ "$NON_INTERACTIVE" -eq 1 ]; then
      UFW_ENABLE=1
    elif prompt_yesno "Configurer le pare-feu UFW (ports SSH + états) ?" y; then
      UFW_ENABLE=1
    fi
  else
    info "UFW non installé ; configuration manuelle du pare-feu recommandée."
  fi

  UDPGW_ENABLE=0
  if [ "$NON_INTERACTIVE" -eq 0 ] && prompt_yesno "Installer un service UDPGW (optionnel, pour UDP via tunnel) ?" n; then
    UDPGW_ENABLE=1
  fi

  # --- Sauvegardes ---
  step "Sauvegarde des configurations existantes"
  backup_file /etc/ssh/sshd_config
  backup_file "$SSHD_DROPIN"
  backup_file /etc/ssh/sshd_config.d/50-cloud-init.conf 2>/dev/null || true

  # --- Déploiement des fichiers ---
  step "Déploiement des fichiers"
  mkdir -p "$INSTALL_PREFIX/scripts" "$INSTALL_PREFIX/config" "$CONF_DIR" "$VAR_DIR" "$LOG_DIR" "$BACKUP_ROOT"
  # Copie locale si disponible, sinon téléchargement depuis le dépôt
  if [ -f "$(dirname "$SELF")/common.sh" ]; then
    cp "$(dirname "$SELF")/common.sh" "$INSTALL_PREFIX/common.sh"
  else
    curl -fsSL "$REPO_RAW/common.sh" -o "$INSTALL_PREFIX/common.sh" || die "Impossible de récupérer common.sh"
  fi
  for s in menu create-account revoke-account status logs diagnose backup restore update udpgw tunnel-shell; do
    src="$(dirname "$SELF")/scripts/$s.sh"
    if [ -f "$src" ]; then
      cp "$src" "$INSTALL_PREFIX/scripts/$s.sh"
    else
      curl -fsSL "$REPO_RAW/scripts/$s.sh" -o "$INSTALL_PREFIX/scripts/$s.sh" 2>/dev/null || true
    fi
    chmod 0755 "$INSTALL_PREFIX/scripts/$s.sh" 2>/dev/null || true
  done
  chmod 0755 "$INSTALL_PREFIX/common.sh"

  # --- Écriture de la config sshd ---
  step "Génération de la configuration OpenSSH"
  mkdir -p /etc/ssh/sshd_config.d
  CFG_SRC="$(dirname "$SELF")/config/10-vps-tunnel.conf"
  if [ ! -f "$CFG_SRC" ]; then
    curl -fsSL "$REPO_RAW/config/10-vps-tunnel.conf" -o "/tmp/10-vps-tunnel.conf.$$" || die "Impossible de récupérer la config sshd depuis le dépôt."
    CFG_SRC="/tmp/10-vps-tunnel.conf.$$"
  fi
  sed -e "s|<SSH_PORT>|$SSH_PORT|g" \
      -e "s|<TUNNEL_USER>|$TUNNEL_USER|g" \
      -e "s|<PASSWORD_AUTH>|$PASSWORD_AUTH|g" \
      "$CFG_SRC" \
      > "$SSHD_DROPIN"
  chmod 0644 "$SSHD_DROPIN"
  info "Drop-in écrit : $SSHD_DROPIN"

  # --- Création de l'utilisateur dédié ---
  step "Création de l'utilisateur dédié : $TUNNEL_USER"
  if ! id "$TUNNEL_USER" >/dev/null 2>&1; then
    useradd -m -s /bin/bash "$TUNNEL_USER"
    info "Utilisateur $TUNNEL_USER créé."
  else
    info "Utilisateur $TUNNEL_USER existe déjà (idempotent)."
  fi
  mkdir -p "/home/$TUNNEL_USER/.ssh"
  chmod 700 "/home/$TUNNEL_USER/.ssh"
  touch "/home/$TUNNEL_USER/.ssh/authorized_keys"
  chmod 600 "/home/$TUNNEL_USER/.ssh/authorized_keys"
  chown -R "$TUNNEL_USER:$TUNNEL_USER" "/home/$TUNNEL_USER/.ssh"

  if [ "$AUTH_METHOD" = "key" ]; then
    if [ "$NON_INTERACTIVE" -eq 0 ]; then
      info "Colle la CLÉ PUBLIQUE SSH du client (une ligne, commence par ssh-ed25519/ssh-rsa/ecdsa)."
      info "Laisse vide et appuie sur Entrée pour ajouter la clé plus tard via le menu."
      local PUBKEY
      PUBKEY="$(prompt_input "Clé publique" "")"
      if [ -n "$PUBKEY" ]; then
        echo "$PUBKEY" >> "/home/$TUNNEL_USER/.ssh/authorized_keys"
        info "Clé ajoutée."
      fi
    fi
  else
    if [ "$NON_INTERACTIVE" -eq 0 ]; then
      warn "Mot de passe activé pour $TUNNEL_USER. Préfère les clés pour la sécurité."
      passwd "$TUNNEL_USER" || warn "Impossible de définir le mot de passe (interactif requis)."
    fi
  fi

  # --- Pare-feu ---
  if [ "$UFW_ENABLE" -eq 1 ]; then
    step "Configuration du pare-feu UFW"
    ufw --force enable
    ufw allow "$SSH_PORT/tcp" comment "vps-tunnel-ssh"
    ufw allow 22/tcp 2>/dev/null || true
    ufw reload
    info "UFW configuré : port $SSH_PORT/tcp ouvert (SSH uniquement)."
    info "N'ouvre PAS le port 80 comme port SSH."
  fi

  # --- UDPGW (optionnel) ---
  local UDPGW_PORT=""
  if [ "$UDPGW_ENABLE" -eq 1 ]; then
    step "Installation de UDPGW (optionnel)"
    UDPGW_PORT="$(prompt_input "Port UDPGW (defaut 7300)" "7300")"
    until is_valid_port "$UDPGW_PORT"; do UDPGW_PORT="$(prompt_input "Port UDPGW" "7300")"; done
    if [ "$NON_INTERACTIVE" -eq 0 ]; then
      warn "UDPGW lié à 127.0.0.1 par défaut (accès via le tunnel SSH)."
      warn "L'exposer publiquement est déconseillé (relais UDP)."
    fi
    "$INSTALL_PREFIX/scripts/udpgw.sh" install --port "$UDPGW_PORT" || warn "Échec install UDPGW (voir logs)."
  fi

  # --- Validation de la config ---
  step "Validation de la configuration sshd"
  if sshd -t 2>/dev/null; then
    info "Configuration sshd valide (sshd -t OK)."
  else
    warn "sshd -t a signalé un avertissement/erreur (non bloquant ici) :"
    sshd -t 2>&1 | sed 's/^/    /' || true
  fi

  # --- Fichier de paramètres + marqueur ---
  step "Enregistrement des paramètres"
  cat > "$SETTINGS_FILE" <<EOF
# Paramètres du serveur de tunnel (générés par install.sh)
VPS_TUNNEL_VERSION="$VPS_TUNNEL_VERSION"
DOMAIN="$DOMAIN"
SSH_PORT="$SSH_PORT"
TUNNEL_USER="$TUNNEL_USER"
AUTH_METHOD="$AUTH_METHOD"
UFW_ENABLED="$UFW_ENABLE"
UDPGW_ENABLED="$UDPGW_ENABLE"
UDPGW_PORT="$UDPGW_PORT"
INSTALLED_AT="$(date -Iseconds)"
EOF
  chmod 0640 "$SETTINGS_FILE"
  echo "$VPS_TUNNEL_VERSION|$(date -Iseconds)" > "$MARKER_FILE"
  chmod 0644 "$MARKER_FILE"

  # Symlink du menu
  ln -sf "$INSTALL_PREFIX/menu.sh" /usr/local/bin/vps-tunnel 2>/dev/null || true

  # Reload sshd
  if [ "$NON_INTERACTIVE" -eq 0 ]; then
    if prompt_yesno "Recharger sshd pour appliquer la configuration maintenant ?" y; then
      systemctl reload ssh 2>/dev/null || systemctl reload sshd 2>/dev/null || service ssh reload 2>/dev/null || warn "Rechargement manuel requis : systemctl reload ssh"
    fi
  fi

  # --- Récapitulatif NPV (paramètres RÉELS uniquement) ---
  step "Paramètres NPV Tunnel (à communiquer au client autorisé)"
  cat <<EOF

------------------------------------------------------------
  PROFIL NPV TUNNEL (serveur réellement installé)
------------------------------------------------------------
  Protocole            : SSH (OpenSSH)
  Nom du profil        : ${DOMAIN}-tunnel
  Hôte                 : $DOMAIN
  Port                 : $SSH_PORT
  Identifiant          : $TUNNEL_USER
  Méthode d'authent.   : $( [ "$AUTH_METHOD" = "key" ] && echo "Clé publique SSH" || echo "Mot de passe" )
EOF
  if [ "$UDPGW_ENABLE" -eq 1 ] && [ -n "$UDPGW_PORT" ]; then
    echo "  Port UDPGW           : $UDPGW_PORT (service installé et lié à 127.0.0.1)"
  else
    echo "  Port UDPGW           : non configuré (service non installé)"
  fi
  cat <<EOF
------------------------------------------------------------
  Remarques :
  - Le client NPV doit utiliser le DOMAINE que VOUS contrôlez.
  - Aucun payload de contournement n'est fourni.
  - Si un opérateur bloque/restreint le port $SSH_PORT, testez
    une connexion autorisée et consultez le menu 'Diagnostic'.
------------------------------------------------------------
EOF

  info "Installation terminée. Lance le menu :  sudo vps-tunnel"
  log_to_file "install OK domain=$DOMAIN port=$SSH_PORT user=$TUNNEL_USER auth=$AUTH_METHOD udpgw=$UDPGW_ENABLE"
}

main "$@"
