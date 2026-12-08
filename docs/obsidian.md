# Obsidian

Obsidian et le vault `~/Obsidian` sont configurés dans `home/obsidian.nix`
(paquet depuis `nixpkgs-unstable`). Les plugins communautaires et les thèmes
proviennent du flake tiers
[`nix-obsidian-extensions`](https://github.com/karaolidis/nix-obsidian-extensions)
et sont liés depuis le Nix store : ils ne peuvent donc pas être mis à jour
depuis l'interface d'Obsidian.

Le vault, les données et les réglages personnels restent dans `~/Obsidian`
(hors dépôt) ; seul le jeu de plugins/thèmes est déclaré.

## Mise à jour des plugins et thèmes

```bash
cd /etc/nixos

# Met à jour uniquement le flake des extensions Obsidian
nix flake update obsidian-extensions

# Vérifie la construction, puis applique
sudo nixos-rebuild build --flake .#nixos
sudo nixos-rebuild switch --flake .#nixos
```

## Ajouter ou retirer un plugin

Modifier la liste `settings.communityPlugins` dans `home/obsidian.nix`, puis
relancer `nixos-rebuild switch`. Les thèmes se gèrent de la même façon via
`settings.themes`.

## Fichiers concernés

- `home/obsidian.nix` : paquet, vault, plugins, thème.
- `flake.nix` : input `obsidian-extensions`.
