# Bac à sable agent (agentbox)

Conteneur `systemd-nspawn` local (`agentbox`) qui héberge les agents et les
outils de gestion de cluster : OpenCode, `omnictl`, `kubectl`, `talosctl`,
`argocd`, `helm`, `velero`, etc. L'objectif : les tokens et l'authentification
vivent **dans le conteneur**, jamais sur l'hôte ; le navigateur reste côté
hôte (il n'y a aucun navigateur dans le conteneur, `BROWSER=echo`).

## Architecture

- Unité : `container@agentbox.service`, `autoStart = false` — démarrée à la
  demande par `ocagent` / `agentlogin`.
- `ephemeral = false` : la racine du conteneur persiste entre les
  redémarrages ; `restartIfChanged = true` : le conteneur est reconstruit
  quand sa configuration change.
- `privateUsers = "pick"` : espace d'UID isolé côté hôte.
- Le conteneur évalue ses propres nixpkgs (sans l'overlay du dépôt) ; les
  paquets spécifiques à l'hôte sont donc passés explicitement via
  `specialArgs` (`agentUnstable`, `agentOmnictl`, `agent-kubeconfig`,
  `agent-login`, `agent-install`).
- L'utilisateur du conteneur est `agent` (uid 1000, `/home/agent`).
  L'identité git y est écrite dans `/etc/gitconfig` pour que les commits faits
  depuis le conteneur portent le bon auteur.

## Durcissement

Côté **hôte** (service qui lance systemd-nspawn) : `ProtectSystem=full`,
`ProtectHome`, `PrivateTmp`, `NoNewPrivileges`, `RestrictSUIDSGID`,
`ProtectKernelTunables`, `ProtectKernelModules`, `MemoryMax=4G`,
`CPUQuota=200%`. Pas de `ProtectControlGroups` : systemd-nspawn doit pouvoir
créer le payload `/machine.slice/container@agentbox.service`.

Dans le **conteneur** : en plus du jeu par défaut de systemd-nspawn,
`--no-new-privileges` et le retrait de `CAP_SYS_PTRACE`, `CAP_NET_RAW`,
`CAP_MKNOD`, `CAP_SYS_CHROOT`, `CAP_DAC_READ_SEARCH`,
`CAP_LINUX_IMMUTABLE`, `CAP_SETFCAP`.

## Variables d'environnement

| Variable | Valeur | Rôle |
|---|---|---|
| `OMNICONFIG` | `/etc/agentbox/omniconfig.yaml` | config Omni, bind mount en lecture seule depuis `/var/lib/agentbox/omniconfig.yaml` |
| `BROWSER` | `echo` | aucune ouverture de navigateur : les URLs s'affichent dans le terminal |
| `KUBECONFIG` | `/home/agent/.kube/config` | kubeconfig Omni (généré par `agent-kubeconfig`) |
| `KUBECACHEDIR` | `/home/agent/.kube/cache` | cache OIDC de kubelogin |
| `AGENT_CLUSTERS` | `k8s-shared` | cluster par défaut de `agentlogin` |

## Commandes

### `ocagent` (hôte)

Démarre le conteneur si besoin, puis :

```bash
ocagent            # session interactive OpenCode (utilisateur agent)
ocagent --shell    # shell bash dans le conteneur
ocagent --stop     # arrête le conteneur
```

### `agentlogin` (hôte)

```bash
agentlogin                 # cluster par défaut ($AGENT_CLUSTERS / k8s-shared)
agentlogin k8s-shared      # un ou plusieurs clusters
```

Pré-authentifie `omnictl`, `kubectl` et `talosctl` **dans le conteneur** :
les URLs de login s'affichent dans votre terminal, à ouvrir dans **votre**
navigateur. Les tokens OIDC restent ensuite dans `/home/agent` du conteneur.

### `agent-kubeconfig <cluster>` (conteneur)

Régénère `~/.kube/config` via `omnictl kubeconfig`. Pas de `--grant-type` :
kubelogin choisit authcode + callback localhost, ce qui produit une URL
ouvrable dans le navigateur de l'hôte ; `--skip-open-browser` est injecté
dans le kubeconfig pour qu'aucun lancement de navigateur ne soit tenté.

### `agent-install <attribut nixpkgs> ...` (conteneur)

Installe des paquets nixpkgs dans le profil de `agent` sans root
(`nix-env -i`) : le socket du daemon Nix de l'hôte est monté dans le
conteneur et `~/.nix-profile/bin` est déjà dans le `PATH`.

```bash
agent-install jq ripgrep fd
```

## Configuration

`/var/lib/agentbox/omniconfig.yaml` (hôte, **hors dépôt**) est monté en
lecture seule dans le conteneur. Un exemple est provisionné dans le conteneur
à `/etc/agentbox/omniconfig.yaml.example` :

```yaml
contexts:
  agent:
    url: https://cedille.na-west-1.omni.siderolabs.io
    auth:
      siderov1:
        identity: louis.raymond2001@gmail.com
context: agent
```

`omnictl` lui-même provient de `nixpkgs-unstable` (overlay,
`pkgs/default.nix`) : sa version suit `nix flake update` + rebuild.

## Dépannage

```bash
sudo machinectl shell agent@agentbox     # shell dans le conteneur
journalctl -u container@agentbox.service # logs de l'unité
```

Dans le conteneur, `omnictl get clusters` et `kubectl get ns` sont les
vérifications de base ; quand un token OIDC a expiré, une URL de
re-authentification s'affiche dans le terminal (à ouvrir dans le navigateur
de l'hôte).

## Fichiers concernés

- `modules/nixos/services/agentbox.nix` : conteneur, durcissement, outils.
- `home/shell.nix` : fonction `agentlogin` côté hôte.
- `home/apps.nix`, `pkgs/default.nix` : `omnictl` (unstable, via l'overlay).
