# Ce qui n'est PAS pris en charge

Ce projet est un outil d'**administration légitime** d'un tunnel SSH sur un
VPS que vous contrôlez. Volontairement, les éléments suivants sont **exclus**
et ne seront ni implémentés ni documentés :

## Techniques de contournement (interdites)
- Aucun **payload** de contournement de réseau ou de proxy.
- Aucune **usurpation d'en-tête `Host`** (faux `Host:`).
- Aucune **usurpation SNI** (faux SNI).
- Aucun **faux en-tête** ou requête forgée visant à tromper un proxy/CDN.
- Aucune méthode visant à **éviter la facturation** ou les règles d'un opérateur.

## Relais et domaines tiers
- **Aucun proxy ouvert** ni **relais tiers**.
- **Aucun domaine d'autrui** : seuls vos propres domaines (que vous contrôlez)
  sont configurés.
- Aucune dépendance vers un service externe non autorisé.

## Transports trompeurs
- Le **port 80 n'est pas présenté comme un port SSH standard**. S'il est
  utilisé, il s'agit du port HTTP standard et doit être configuré explicitement
  sur votre domaine, avec **TLS** et sans usurpation.
- Tout transport HTTP/WebSocket proposé doit être **explicitement configuré**
  sur le domaine de l'administrateur, avec TLS et sans usurpation. Ce projet ne
  fournit pas de serveur HTTP/WebSocket par défaut.

## Promesses d'opérateur
- **Aucune compatibilité spéciale avec Orange Cameroun** (ni aucun autre
  opérateur) n'est promise.
- Un opérateur peut bloquer/restreindre des ports et protocoles ; cela relève
  de sa politique réseau, pas de ce projet.

## UDPGW
- Le **port UDPGW n'est documenté dans NPV que si** le service est réellement
  installé **et** sécurisé (lié à `127.0.0.1` par défaut). Une exposition
  publique d'UDPGW n'est pas supportée.

## Secrets
- Aucun secret (mot de passe, clé privée, token) n'est demandé ni stocké dans
  le dépôt. Les clés publiques sont fournies par l'administrateur au moment de
  la création de compte.
