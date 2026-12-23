#!/usr/bin/env bash
# tunnel-shell.sh - commande forcée pour un compte de tunnel (optionnel).
# Utilisé uniquement si 'ForceCommand' est activé dans la config sshd.
# Il n'exécute AUCUNE commande demandée par le client : il maintient la
# session ouverte le temps du tunnel puis se termine proprement.
# Le transfert TCP (canal direct-tcpip) reste autorisé par AllowTcpForwarding.

echo "Connexion de tunnel autorisee. Aucune commande interactive n'est permise."
echo "Session maintenue tant que le tunnel est actif..."
# Attend la fin de la session SSH (le client coupe la connexion).
while true; do
  # Lit sur stdin sans rien faire ; se termine si la connexion est fermée.
  if ! read -r -t 3600 _; then
    break
  fi
done
exit 0
