#!/usr/bin/env bash
# test-common.sh - Tests unitaires des fonctions de common.sh
set -uo pipefail
cd "$(dirname "$0")/.."
# shellcheck source=/dev/null
. src/common.sh

fail=0
assert_eq()   { if [ "$1" = "$2" ]; then :; else echo "FAIL: $3 (got '$1' expected '$2')"; fail=1; fi }
assert_true() { if eval "$1" >/dev/null 2>&1; then :; else echo "FAIL: $2"; fail=1; fi }
assert_false(){ if eval "$1" >/dev/null 2>&1; then echo "FAIL: $2"; fail=1; else :; fi }

# --- FQDN ---
assert_true  'is_valid_fqdn tunnel.example.com' 'fqdn valide'
assert_true  'is_valid_fqdn sub.tunnel.example.com' 'fqdn sous-domaine'
assert_false 'is_valid_fqdn not_a_domain' 'fqdn invalide (pas de point)'
assert_false 'is_valid_fqdn -leading.example.com' 'fqdn tiret initial'
assert_false 'is_valid_fqdn example' 'fqdn tld manquant'

# --- Ports ---
assert_true  'is_valid_port 22'     'port 22'
assert_true  'is_valid_port 1'      'port 1'
assert_true  'is_valid_port 65535'  'port 65535'
assert_false 'is_valid_port 0'      'port 0 invalide'
assert_false 'is_valid_port 70000'  'port >65535 invalide'
assert_false 'is_valid_port abc'    'port non numerique'
assert_false 'is_valid_port 22a'    'port avec suffixe'

# --- Empreinte ---
fp="$(gen_fingerprint src/common.sh)"
assert_true '[[ "$fp" =~ ^[0-9a-f]{64}$ ]]' "empreinte 64 hex (got '$fp')"

# --- OS ---
os="$(detect_os)"
assert_true '[[ -n "$os" ]]' 'detect_os non vide'

exit $fail
