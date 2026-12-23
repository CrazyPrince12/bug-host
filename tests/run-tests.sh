#!/usr/bin/env bash
# run-tests.sh - Lance l'ensemble des tests du projet.
set -uo pipefail
cd "$(dirname "$0")/.."

overall=0
for t in tests/test-common.sh tests/test-config.sh tests/test-install.sh; do
  echo ""
  echo "##########################################################"
  echo "# $t"
  echo "##########################################################"
  if bash "$t"; then
    echo "RESULT: $t -> OK"
  else
    echo "RESULT: $t -> ECHEC"
    overall=1
  fi
done

echo ""
if [ "$overall" -eq 0 ]; then
  echo "TOUS LES TESTS SONT PASSÉS."
else
  echo "CERTAINS TESTS ONT ÉCHOUÉ."
fi
exit $overall
