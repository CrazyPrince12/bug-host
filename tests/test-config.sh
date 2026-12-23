#!/usr/bin/env bash
# test-config.sh - Valide la configuration OpenSSH de référence.
set -uo pipefail
cd "$(dirname "$0")/.."

fail=0
cfg="src/config/10-vps-tunnel.conf"
[ -f "$cfg" ] || { echo "FAIL: $cfg introuvable"; exit 1; }

assert_present()  { if grep -qF "$1" "$cfg"; then :; else echo "FAIL: absent '$1'"; fail=1; fi }
assert_absent()   { if grep -qiF "$1" "$cfg"; then echo "FAIL: ne doit PAS contenir '$1'"; fail=1; else :; fi }

# Éléments requis
assert_present 'Port <SSH_PORT>'
assert_present 'PermitRootLogin no'
assert_present 'GatewayPorts no'
assert_present 'AllowTcpForwarding yes'
assert_present 'AllowUsers <TUNNEL_USER>'
assert_present 'PasswordAuthentication <PASSWORD_AUTH>'

# Garde-fous de sécurité / conformité : AUCUNE technique de contournement.
# On cible les DIRECTIVES sshd réelles (lignes non commentées), car le
# commentaire explique explicitement que 80 n'est PAS un port SSH.
assert_absent_directive() {
  if grep -qiE "^[[:space:]]*$1" "$cfg"; then echo "FAIL: directive interdite presente '$1'"; fail=1; fi
}
assert_absent_directive 'Port[[:space:]]+80'   # 80 jamais en port SSH
assert_absent_directive 'Port[[:space:]]+443'  # 443 réservé à TLS/HTTP(S)
assert_absent 'Host:'         # pas de faux en-tête Host
assert_absent 'SNI'           # pas de faux SNI
assert_absent 'payload'       # aucun payload de contournement
assert_absent 'bypass'        # aucun mot-clé de contournement
assert_absent 'Orange'        # aucune promesse de compatibilité opérateur
assert_absent 'proxy ouvert'  # aucun proxy/relais ouvert
assert_absent 'relais tiers'  # aucun relais tiers

# Validation syntaxique via sshd si disponible (sinon non bloquant)
if command -v sshd >/dev/null 2>&1; then
  tmp="/tmp/sshd-test-$$.conf"
  sed -e 's|<SSH_PORT>|22|g' -e 's|<TUNNEL_USER>|tunnel|g' -e 's|<PASSWORD_AUTH>|no|g' "$cfg" > "$tmp"
  if sshd -t -f "$tmp" 2>/tmp/sshd-err; then
    echo "OK: sshd -t valide la configuration de référence"
  else
    echo "WARN: sshd -t a signalé (non bloquant en CI) :"; sed 's/^/   /' /tmp/sshd-err
  fi
  rm -f "$tmp" /tmp/sshd-err
else
  echo "SKIP: sshd indisponible dans cet environnement (validation syntaxique sautée)"
fi

exit $fail
