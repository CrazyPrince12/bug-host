# Revue des risques

Projet : serveur de tunnel SSH auto-hébergé sur un VPS que **vous** contrôlez,
avec **votre** propre domaine. Ce document évalue les risques et les mesures
prises. Il ne promet aucune compatibilité spéciale avec un opérateur donné.

## Modèle de menace et hypothèses

- Vous êtes propriétaire du VPS, du nom de domaine et des réseaux utilisés.
- Les comptes de tunnel sont créés et révoqués par vos soins.
- L'usage respecte les lois locales et les conditions des fournisseurs
  (VPS, registraire, FAI/opérateur réseau).

## Risques et atténuations

| Risque | Impact | Atténuation mise en place |
|--------|--------|---------------------------|
| Force brute sur SSH | Accès non autorisé | `MaxAuthTries 3`, `LoginGraceTime 20`, clés recommandées, `PermitRootLogin no`, `PermitEmptyPasswords no` |
| Relais ouvert (abuse) | Votre VPS utilisé par des tiers | Utilisateur dédié non privilégié, `GatewayPorts no`, `AllowUsers` restrictif, révocation simple |
| Fuite d'identité | Traçabilité réduite | Journalisation `VERBOSE` + journaux **expurgés** par défaut |
| Blocage par l'opérateur | Tunnel indisponible | Aucune technique de contournement fournie ; diagnostic et tests documentés |
| Pose d'UDPGW public | Relais UDP ouvert | UDPGW lié à `127.0.0.1` par défaut ; exposition publique déconseillée et non supportée |
| Erreur de configuration | Coupure d'accès SSH | Sauvegarde automatique avant modification + procédure de **restauration** ; `sshd -t` validé |
| Perte de clés | Verrouillage | `authorized_keys` sauvegardés dans les snapshots |

## Considérations sur UDPGW

UDPGW (badvpn) relaie l'UDP sur TCP. S'il est lié à une IP publique, il
constitue un **relais UDP ouvert** utilisable par des tiers. Par défaut ce
projet le lie à `127.0.0.1` : les clients doivent acheminer le trafic via leur
connexion SSH (forward local). L'exposition publique n'est pas couverte par le
support de ce projet.

## Restrictions réseau des opérateurs

Un opérateur (FAI) peut **légitimement** bloquer ou restreindre certains ports
et protocoles. Ce projet :
- n'invente aucun payload ;
- n'usurpe aucun en-tête `Host` ni SNI ;
- n'utilise aucun proxy/relais tiers ;
- documente uniquement comment **tester une connexion autorisée** et diagnostiquer.

## Surface d'attaque minimale

- Ports ouverts uniquement sur demande (SSH + états UFW) ; le port 80 n'est
  jamais présenté comme port SSH.
- Transfert TCP autorisé (nécessaire au tunnel) mais `GatewayPorts no`.
- Aucun service web, proxy ou DNS est ajouté par ce projet.
