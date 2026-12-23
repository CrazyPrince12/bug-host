#!/usr/bin/env bash
# diagnose.sh - Tests de diagnostic sur le serveur de tunnel.
# Vérifie la config, l'écoute, le DNS local, le pare-feu et propose un
# test de connexion AUTORISÉE (depuis une machine que vous contrôlez).
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
for c in "$SCRIPT_DIR/../common.sh" "/usr/local/sbin/vps-tunnel/common.sh"; do
  [ -f "$c" ] && { . "$c"; break; }
done

echo "${C_BOLD}=== Diagnostic ===${C_RESET}"

step "1) Validité de la configuration sshd"
if sshd -t 2>/dev/null; then info "sshd -t : OK"; else warn "sshd -t : erreurs"; sshd -t 2>&1 | sed 's/^/   /'; fi

step "2) Écoute du port SSH"
DOMAIN=""; SSH_PORT="22"
[ -f "$SETTINGS_FILE" ] && { DOMAIN="$(grep '^DOMAIN=' "$SETTINGS_FILE" | cut -d= -f2)"; SSH_PORT="$(grep '^SSH_PORT=' "$SETTINGS_FILE" | cut -d= -f2)"; }
if ss -tln 2>/dev/null | grep -qE ":$SSH_PORT\b"; then info "Le port $SSH_PORT écoute."; else warn "Le port $SSH_PORT n'écoute pas."; fi

step "3) Résolution DNS locale du domaine"
if [ -n "$DOMAIN" ]; then
  if getent hosts "$DOMAIN" >/dev/null 2>&1; then
    info "$DOMAIN résolu localement vers : $(getent hosts "$DOMAIN" | awk '{print $1}')"
  else
    warn "$DOMAIN non résolu depuis ce serveur (normal si le DNS pointe vers une autre IP)."
  fi
  info "Vérifie que le DNS public (A/AAAA) de $DOMAIN pointe vers l'IP de CE VPS."
else
  warn "Domaine inconnu (relance l'installation)."
fi

step "4) Pare-feu"
if command -v ufw >/dev/null 2>&1; then
  if ufw status | grep -qw "$SSH_PORT/tcp"; then info "UFW autorise $SSH_PORT/tcp."; else warn "UFW ne semble pas autoriser $SSH_PORT/tcp."; fi
else
  info "UFW absent : vérifie iptables/nftables manuellement."
fi

step "5) Comptes actifs"
if [ -f "$ACCOUNTS_FILE" ]; then
  while IFS='|' read -r u d; do [ -n "$u" ] && printf '  - %s\n' "$u"; done < "$ACCOUNTS_FILE"
fi

step "6) Test de connexion AUTORISÉE (depuis une machine que vous contrôlez)"
cat <<EOF
Pour tester une connexion légale vers VOTRE serveur, depuis un poste autorisé :
  ssh -p $SSH_PORT $TUNNEL_USER@$DOMAIN -N -D 1080
Cela ouvre un proxy SOCKS local (1080) via le tunnel. Vérifie ensuite ton
IP publique : elle doit correspondre à l'IP de sortie de CE VPS.

REMARQUE : un opérateur (FAI) peut bloquer ou restreindre certains ports et
protocoles. Si la connexion échoue, teste depuis un réseau différent et
consulte les journaux (menu -> Journaux). Aucune méthode de contournement
n'est fournie par ce projet.
EOF

step "7) Vérification des garde-fous de sécurité"
[ -f "$SSHD_DROPIN" ] || warn "Drop-in sshd absent."
grep -q 'PermitRootLogin no' "$SSHD_DROPIN" 2>/dev/null && info "Root interdit : OK" || warn "PermitRootLogin non défini sur no."
grep -q 'GatewayPorts no' "$SSHD_DROPIN" 2>/dev/null && info "GatewayPorts fermé : OK" || warn "GatewayPorts non défini sur no."
grep -q 'AllowTcpForwarding yes' "$SSHD_DROPIN" 2>/dev/null && info "Transfert TCP autorisé (nécessaire au tunnel) : OK" || warn "AllowTcpForwarding manquant."
grep -q 'Port 80' "$SSHD_DROPIN" 2>/dev/null && warn "Le port 80 est présent comme port SSH (déconseillé) !" || info "Aucun port 80 en tant que port SSH : OK"
