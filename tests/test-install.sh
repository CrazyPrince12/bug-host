#!/usr/bin/env bash
# test-install.sh - Vérifie la syntaxe de tous les scripts et le comportement
# de l'option --print-fingerprint (sans rien modifier, sans root).
set -uo pipefail
cd "$(dirname "$0")/.."

fail=0

check_syntax() {
  for f in "$@"; do
    if bash -n "$f" 2>/tmp/syntax-err; then
      echo "OK: syntaxe $f"
    else
      echo "FAIL: syntaxe $f"; sed 's/^/   /' /tmp/syntax-err; fail=1
    fi
  done
}

echo "--- Vérification de la syntaxe (bash -n) ---"
check_syntax src/common.sh src/install.sh src/uninstall.sh src/menu.sh src/scripts/*.sh

echo "--- Option --print-fingerprint (sans root, sans modification) ---"
fp="$(bash src/install.sh --print-fingerprint 2>/dev/null | tail -1)"
if [[ "$fp" =~ ^[0-9a-f]{64}$ ]]; then
  echo "OK: empreinte renvoyée ($fp)"
else
  echo "FAIL: --print-fingerprint a renvoyé '$fp'"; fail=1
fi

echo "--- Option --show-content (affiche le contenu) ---"
if bash src/install.sh --show-content 2>/dev/null | grep -q 'install.sh'; then
  echo "OK: --show-content affiche le script"
else
  echo "FAIL: --show-content n'a pas affiché le contenu"; fail=1
fi

echo "--- Aucune modification de fichier système en mode empreinte ---"
if [ ! -f /etc/ssh/sshd_config.d/10-vps-tunnel.conf ]; then
  echo "OK: aucun fichier système créé par le test d'empreinte"
else
  echo "WARN: /etc/ssh/sshd_config.d/10-vps-tunnel.conf existe déjà (hors du test)"
fi

exit $fail
