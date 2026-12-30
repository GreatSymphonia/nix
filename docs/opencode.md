# OpenCode

OpenCode est installé en deux parties :

- **CLI/TUI** : module Home Manager `programs.opencode` dans `home/opencode.nix` ;
- **client desktop** : paquet `opencode-desktop`, ajouté à `home.packages`.

Les deux proviennent de `nixpkgs-unstable` (version 2.x). Le handler
`x-scheme-handler/opencode` est enregistré pour que les liens `opencode://`
ouvrent le client desktop.

## Configuration actuelle

```nix
programs.opencode = {
  enable = true;
  package = pkgs.unstable.opencode;
  settings = {
    autoupdate = false;
    provider.omniroute = {
      npm = "@ai-sdk/openai-compatible";
      name = "OmniRoute";
      options = {
        baseURL = "https://omniroute.etsmtl.club/v1";
        apiKey = "{file:$HOME/.config/opencode/omniroute.key}";
      };
      models = {
        "auto".name = "Auto-Combo";
        "qwen4:35b-a3b-mq4-xts".name = "Qwen 3.8 Hipfire";
      };
    };
  };
  tui.theme = "system";
  extraPackages = with pkgs; [ git ripgrep fd ];
};
```

`autoupdate = false` est important : sans cela, OpenCode tenterait de se
mettre à jour hors de Nix et le binaire deviendrait incohérent avec le flake.

## Clé API

Le provider OmniRoute lit la clé dans `~/.config/opencode/omniroute.key` :
le fichier est lu au chargement et son contenu sert de clé API — le chemin,
jamais la clé, est référencé dans la configuration. Le fichier vit hors
dépôt :

```bash
install -Dm600 /dev/stdin ~/.config/opencode/omniroute.key <<< "VOTRE_CLE"
```

Sans fichier (ou vide), le provider ne fonctionne pas. En cas de rotation,
remplacer le contenu du fichier puis relancer OpenCode.

## Mise à jour

La version suit `nixpkgs-unstable` :

```bash
sudo nix flake update --flake /etc/nixos
sudo nixos-rebuild switch --flake /etc/nixos#nixos
```

## Repli 1 — revenir aux paquets stables

Si une régression unstable bloque l'usage, remplacer dans `home/opencode.nix` :

```nix
package = pkgs.opencode;                   # au lieu de pkgs.unstable.opencode
home.packages = [ pkgs.opencode-desktop ];  # au lieu de pkgs.unstable.opencode-desktop
```

La version stable de nixpkgs 26.05 est 1.15.10. Le reste de la configuration
(provider, thème, handler MIME) reste identique.

## Repli 2 — verrouiller un modèle

Deux modèles sont exposés par le provider OmniRoute : `auto` (Auto-Combo) et
`qwen4:35b-a3b-mq4-xts`. Pour forcer l'un d'eux au lieu du choix par défaut :

```nix
programs.opencode.settings.model = "omniroute/auto";
```

## Vérification

```bash
opencode --version
command -v opencode-desktop
xdg-mime query default x-scheme-handler/opencode
ls -l ~/.config/opencode/omniroute.key
```

La troisième commande doit renvoyer `ai.opencode.desktop.desktop`. Dans le
TUI, `/models` doit lister les modèles OmniRoute.
