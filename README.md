# VPS Tunnel — Serveur de tunnel SSH auto-hébergé

Outil d'administration pour exploiter un **tunnel SSH sur un VPS que vous
contrôlez**, avec **votre propre domaine**, et une configuration documentée
pour le client **NPV Tunnel**.

> ✅ Usage autorisé uniquement sur des domaines, serveurs et réseaux dont vous
> êtes propriétaire. Le projet refuse par conception tout proxy ouvert, relais
> tiers, domaine d'autrui, faux en-tête `Host`/SNI, payload de contournement ou
> méthode visant à éviter la facturation/règles d'un opérateur. Voir
> [`docs/NOT_SUPPORTED.md`](docs/NOT_SUPPORTED.md).

## Arborescence

```
bug-host/
├── README.md
├── docs/
│   ├── RISK_REVIEW.md        # Revue des risques
│   └── NOT_SUPPORTED.md      # Ce qui n'est pas pris en charge
├── src/
│   ├── install.sh            # Installateur (empreinte + confirmation + assistant)
│   ├── uninstall.sh          # Désinstallation propre (+ sauvegarde)
│   ├── menu.sh               # Menu terminal interactif
│   ├── common.sh             # Bibliothèque partagée
│   ├── config/
│   │   └── 10-vps-tunnel.conf# Drop-in OpenSSH (privilèges minimaux)
│   └── scripts/              # status, create/revoke-account, logs,
│                             # diagnose, backup, restore, update, udpgw
└── tests/                    # Tests (syntaxe, config, empreinte)
```

## Prérequis

- VPS Ubuntu **22.04** ou **24.04** (accès root/sudo).
- Un **nom de domaine que vous contrôlez** (ex. `tunnel.example.com`).
- Accès à la zone DNS de ce domaine.
- OpenSSH-server (installé automatiquement si absent).

## DNS

Créez un enregistrement pointant votre domaine vers l'IP publique du VPS :

```
tunnel.example.com.  IN  A    <IP_PUBLIQUE_DU_VPS>
# optionnel, pour IPv6 :
tunnel.example.com.  IN  AAAA <IPV6_DU_VPS>
```

Vérifiez depuis une machine externe : `dig +short tunnel.example.com`.

## Installation (commande unique depuis le dépôt)

```bash
curl -fsSL https://raw.githubusercontent.com/CrazyPrince12/bug-host/main/install.sh | sudo bash
```

Le script, **avant toute modification** :
1. affiche son **empreinte SHA-256** et rappelle l'usage autorisé ;
2. propose d'afficher son contenu puis demande **confirmation** ;
3. vérifie le système (OS, OpenSSH, droits root) ;
4. **sauvegarde** toute configuration qu'il va modifier ;
5. guide pas à pas : domaine/DNS, port SSH, pare-feu, utilisateur dédié,
   authentification (clé recommandée), tests.

L'installation est **idempotente**, **journalisée** (`/var/log/vps-tunnel/`)
et dispose d'une **procédure de retour arrière** (sauvegarde + restauration).

> 🔒 Sécurité : authentification par **clé SSH** privilégiée, `root` interdit,
> `GatewayPorts no`, `MaxAuthTries 3`, utilisateur dédié non privilégié.
> Le **port 80 n'est jamais présenté comme un port SSH**.

## Configuration NPV Tunnel autorisée

Une fois l'installation terminée, le script affiche **uniquement** les
paramètres correspondant au serveur réellement installé et à votre domaine :

| Paramètre            | Valeur                                  |
|----------------------|-----------------------------------------|
| Protocole            | SSH (OpenSSH)                           |
| Nom du profil        | `<domaine>-tunnel`                      |
| Hôte                 | votre domaine (`tunnel.example.com`)    |
| Port                 | port SSH choisi (ex. 22)                |
| Identifiant          | utilisateur de tunnel créé              |
| Méthode d'auth.      | Clé publique SSH (ou mot de passe)      |
| Port UDPGW           | **uniquement** si installé et sécurisé  |

Aucun payload n'est inventé. Si NPV exige une option particulière, elle n'est
documentée que pour un endpoint vous appartenant et vérifiée par les tests.

## Commandes du menu

```bash
sudo vps-tunnel
```

| Action            | Raccourci | Description |
|-------------------|-----------|-------------|
| Statut            | 1 | État du service, ports, comptes, pare-feu |
| Créer un compte   | 2 | Nouvel utilisateur + clé + `AllowUsers` |
| Révoquer un compte| 3 | Verrouille/retire un compte (et sessions) |
| Journaux expurgés | 4 | Logs anonymisés (pas d'IP/clé) |
| Diagnostic        | 5 | `sshd -t`, écoute, DNS, garde-fous |
| Sauvegarde        | 6 | Snapshot config + comptes + clés publiques |
| Restauration      | 7 | Restitue une sauvegarde (retour arrière) |
| Mise à jour       | 8 | Met à jour les scripts depuis le dépôt |
| Désinstallation   | 9 | Retrait propre (+ sauvegarde préalable) |

## Dépannage

- **Connexion refusée** : vérifiez le port SSH (`sshd -t`, `ufw status`,
  `ss -tlnp`), puis les journaux (`sudo vps-tunnel` → Journaux).
- **Blocage par l'opérateur** : un FAI peut restreindre certains ports/protocoles.
  Testez une connexion autorisée depuis un réseau différent. Aucune méthode de
  contournement n'est fournie par ce projet.
- **Clé refusée** : ajoutez la clé publique via `Créer un compte` ou
  `echo "<pubkey>" >> ~/.ssh/authorized_keys` de l'utilisateur.

## Désinstallation

```bash
sudo vps-tunnel          # -> 9) Désinstallation
# ou directement :
sudo /usr/local/sbin/vps-tunnel/uninstall.sh
```

Une sauvegarde est créée automatiquement avant suppression ; restaurez-la via
le menu « Restauration ».

## Tests

```bash
bash tests/run-tests.sh
```

## Sécurité & limites

Voir [`docs/RISK_REVIEW.md`](docs/RISK_REVIEW.md) et
[`docs/NOT_SUPPORTED.md`](docs/NOT_SUPPORTED.md). Aucun secret n'est demandé
ni stocké dans ce dépôt.
