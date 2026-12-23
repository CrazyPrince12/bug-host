#!/usr/bin/env bash
# udpgw.sh - Installation optionnelle d'un service UDPGW (badvpn).
#
# SÉCURITÉ : par défaut, le service est lié à 127.0.0.1. Le trafic UDP des
# clients doit arriver VIA le tunnel SSH (forward local), et NON être exposé
# publiquement. L'exposition d'UDPGW sur une IP publique constitue un relais
# UDP ouvert : c'est déconseillé et non couvert par le support de ce projet.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
for c in "$SCRIPT_DIR/../common.sh" "/usr/local/sbin/vps-tunnel/common.sh"; do
  [ -f "$c" ] && { . "$c"; break; }
done

require_root

ACTION="${1:-install}"
PORT="7300"
BIND="127.0.0.1"

while [ $# -gt 0 ]; do
  case "$1" in
    install|uninstall|status) ACTION="$1"; shift ;;
    --port) PORT="$2"; shift 2 ;;
    --bind) BIND="$2"; shift 2 ;;
    *) warn "Arg ignoré : $1"; shift ;;
  esac
done

UNIT="/etc/systemd/system/udpgw.service"

case "$ACTION" in
  status)
    systemctl is-active --quiet udpgw && info "UDPGW actif" || warn "UDPGW inactif"
    exit 0 ;;
  uninstall)
    systemctl stop udpgw 2>/dev/null; systemctl disable udpgw 2>/dev/null
    rm -f "$UNIT" /usr/local/bin/udpgw
    systemctl daemon-reload 2>/dev/null
    info "UDPGW désinstallé."
    exit 0 ;;
esac

# --- Installation par compilation de badvpn (commit épinglé) ---
info "Compilation de badvpn/udpgw (nécessite build-essential, cmake, git)."
apt-get update -y
apt-get install -y build-essential cmake git
TMP="$(mktemp -d)"
git clone --depth 1 https://github.com/ambrop72/badvpn.git "$TMP/badvpn" 2>/dev/null || die "Clonage badvpn impossible (réseau requis)."
mkdir -p "$TMP/badvpn/build" && cd "$TMP/badvpn/build"
cmake .. -DCMAKE_BUILD_TYPE=Release >/dev/null 2>&1
make udpgw 2>/dev/null || die "Compilation udpgw impossible."
cp udpgw /usr/local/bin/udpgw 2>/dev/null || die "Copie udpgw impossible."
chmod 0755 /usr/local/bin/udpgw
rm -rf "$TMP"

# --- Unité systemd liée à 127.0.0.1 ---
cat > "$UNIT" <<EOF
[Unit]
Description=UDPGW tunnel service (bound to $BIND)
After=network.target

[Service]
ExecStart=/usr/local/bin/udpgw --listen-addr $BIND:$PORT
Restart=on-failure
User=nobody
NoNewPrivileges=true
ProtectSystem=strict
ProtectHome=true

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable --now udpgw
info "UDPGW installé et démarré sur $BIND:$PORT (lié à localhost par défaut)."
info "Pour que les clients l'utilisent, ils doivent forwarder le port via leur"
info "connexion SSH (ex: ssh -L $PORT:127.0.0.1:$PORT ...). Ne l'expose pas publiquement."
log_to_file "udpgw install bind=$BIND port=$PORT"
