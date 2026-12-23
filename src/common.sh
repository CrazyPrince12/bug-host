#!/usr/bin/env bash
# common.sh - bibliothèque partagée pour vps-tunnel
# Sourceable par tous les scripts du projet. Ne définit aucun secret.
#
# Emplacement par défaut après installation : /usr/local/sbin/vps-tunnel/common.sh
# En développement (depuis le dépôt), il est trouvé automatiquement.

VPS_TUNNEL_VERSION="1.0.0"

# Répertoires (surchargeables via variables d'environnement)
INSTALL_PREFIX="${INSTALL_PREFIX:-/usr/local/sbin/vps-tunnel}"
CONF_DIR="${CONF_DIR:-/etc/vps-tunnel}"
VAR_DIR="${VAR_DIR:-/var/lib/vps-tunnel}"
LOG_DIR="${LOG_DIR:-/var/log/vps-tunnel}"
BACKUP_ROOT="${BACKUP_ROOT:-/var/backups/vps-tunnel}"
SSHD_DROPIN="/etc/ssh/sshd_config.d/10-vps-tunnel.conf"
MARKER_FILE="${CONF_DIR}/installed.flag"
SETTINGS_FILE="${CONF_DIR}/settings.conf"
ACCOUNTS_FILE="${CONF_DIR}/accounts.list"

# Couleurs (désactivées si non terminal)
if [ -t 1 ]; then
  C_RESET=$'\033[0m'; C_RED=$'\033[31m'; C_GREEN=$'\033[32m'
  C_YELLOW=$'\033[33m'; C_BLUE=$'\033[34m'; C_BOLD=$'\033[1m'
else
  C_RESET=''; C_RED=''; C_GREEN=''; C_YELLOW=''; C_BLUE=''; C_BOLD=''
fi

log()  { printf "${C_BLUE}[%s]${C_RESET} %s\n" "$(date '+%H:%M:%S')" "$*" >&2; }
info() { printf "${C_GREEN}[INFO]${C_RESET} %s\n" "$*" >&2; }
warn() { printf "${C_YELLOW}[WARN]${C_RESET} %s\n" "$*" >&2; }
err()  { printf "${C_RED}[ERR ]${C_RESET} %s\n" "$*" >&2; }
die()  { err "$*"; exit 1; }
step() { printf "${C_BOLD}==> %s${C_RESET}\n" "$*" >&2; }

# Journalisation sur disque (si les droits le permettent)
log_to_file() {
  mkdir -p "$LOG_DIR" 2>/dev/null || return 0
  printf '%s %s\n' "$(date -Iseconds)" "$*" >> "$LOG_DIR/vps-tunnel.log" 2>/dev/null || true
}

# Demande oui/non. $1 = question, $2 = défaut (y|n)
prompt_yesno() {
  local prompt="$1" def="${2:-n}" ans
  while true; do
    if [ "$def" = "y" ]; then read -r -p "$prompt [O/n] " ans
    else read -r -p "$prompt [o/N] " ans; fi
    ans="${ans:-$def}"
    case "$ans" in
      o|O|y|Y|oui|OUI) return 0 ;;
      n|N|non|NON) return 1 ;;
      *) echo "Réponds par o ou n." ;;
    esac
  done
}

# Saisie texte. $1 = question, $2 = défaut
prompt_input() {
  local prompt="$1" def="${2:-}" val
  read -r -p "$prompt${def:+ [$def]} " val
  printf '%s' "${val:-$def}"
}

# Valide un nom d'hôte / FQDN (simple, sans point final ni espaces)
is_valid_fqdn() {
  local h="$1"
  [[ "$h" =~ ^[a-zA-Z0-9](([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?\.)+[a-zA-Z]{2,}$ ]]
}

# Valide un numéro de port TCP/UDP (1-65535)
is_valid_port() {
  [[ "$1" =~ ^[0-9]+$ ]] && [ "$1" -ge 1 ] && [ "$1" -le 65535 ]
}

require_root() {
  [ "$(id -u)" -eq 0 ] || die "Ce script doit être exécuté en tant que root (utilise sudo)."
}

detect_os() {
  if [ -r /etc/os-release ]; then
    . /etc/os-release
    printf '%s %s\n' "$ID" "$VERSION_ID"
  else
    printf 'unknown\n'
  fi
}

is_supported_os() {
  local os; os="$(detect_os)"
  case "$os" in
    "ubuntu 22.04"|"ubuntu 24.04") return 0 ;;
    *) return 1 ;;
  esac
}

# Sauvegarde un fichier existant avant modification
backup_file() {
  local f="$1"
  [ -e "$f" ] || return 0
  mkdir -p "$BACKUP_ROOT"
  local ts; ts="$(date +%Y%m%d-%H%M%S)"
  local dest="$BACKUP_ROOT/$(echo "$f" | tr '/' '_').$ts.bak"
  cp -a "$f" "$dest" && info "Sauvegarde : $f -> $dest"
}

# Empreinte SHA-256 d'un fichier
gen_fingerprint() {
  sha256sum "$1" 2>/dev/null | awk '{print $1}'
}

# Charge la bibliothèque commune depuis plusieurs emplacements possibles
load_common() {
  local self="${BASH_SOURCE[0]}"
  local dir; dir="$(cd "$(dirname "$self")" 2>/dev/null && pwd)"
  local candidates=(
    "$dir/common.sh"
    "$dir/../common.sh"
    "/usr/local/sbin/vps-tunnel/common.sh"
  )
  for c in "${candidates[@]}"; do
    if [ -f "$c" ]; then
      # shellcheck source=/dev/null
      . "$c"
      return 0
    fi
  done
  echo "common.sh introuvable (chemin: $dir)" >&2
  exit 1
}

is_installed() { [ -f "$MARKER_FILE" ]; }
