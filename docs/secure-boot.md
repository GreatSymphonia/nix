# Secure Boot

Le Secure Boot est actif sur cet hôte avec des clés générées localement
(PK/KEK/db), en préservant le dual-boot Windows : le certificat Microsoft
UEFI CA reste dans le `db`, Windows valide donc toujours via sa propre
signature, jamais re-signée.

## Composants

- **lanzaboote** (input du flake, `modules/nixos/hardware/boot.nix`) :
  remplace le stub systemd-boot par un stub signé et signe automatiquement
  chaque nouvelle génération NixOS au rebuild.
- **`/etc/secureboot`** : le pkiBundle (clés PK/KEK/db + GUID), hors dépôt.
- **`sbctl`** : CLI de vérification/enrôlement, exposée aux paquets système.
  `/etc/sbctl/sbctl.conf` pointe explicitement vers `/etc/secureboot` : sans
  ce fichier, la CLI retombe sur `/var/lib/sbctl` (défaut), qui ne correspond
  pas au pkiBundle de lanzaboote.
- **`nixsecureboot-check`** (`home/shell.nix`) : lance `sudo sbctl verify` ;
  appelé automatiquement par les alias `nixrebuild`, `nixboot` et
  `nixupdate`.

## Routine

Rien à faire manuellement : les alias ci-dessus vérifient la signature après
chaque rebuild qui touche le bootloader.

## Vérification

```bash
sudo sbctl status
sudo sbctl verify
```

Résultats attendus :

- `sbctl status` : Setup Mode désactivé, Secure Boot activé,
  `Vendor Keys: microsoft` (le certificat Microsoft a bien été conservé).
- Toutes les générations NixOS présentes : `✓ signed`.
- `bootmgfw.efi` (Windows) : `✗ not signed` — **faux négatif attendu** :
  `sbctl verify` ne reconnaît que les fichiers signés par les clés du
  pkiBundle ; la signature Microsoft, elle, reste valide.
- Éventuel résidu `kernel-*.efi` pré-lanzaboote : plus référencé par aucune
  entrée de boot ; nettoyé par le garbage collector au fil des rebuilds
  (`boot.loader.systemd-boot.configurationLimit = 5`).

## Ré-enrôlement (si les clés changent)

`sbctl setup` ne touche **jamais** aux variables EFI : seule
`sbctl enroll-keys` écrit les clés dans le firmware. Séquence :

1. Repasser le firmware en Setup Mode (UEFI BIOS).
2. `sudo sbctl enroll-keys --microsoft` — conserve le certificat Microsoft
   dans le `db` (indispensable au dual-boot Windows).
3. Vérifier : `sudo sbctl status` puis `sudo sbctl verify`.
4. Redémarrer une fois dans Windows pour confirmer le dual-boot.

## Fichiers concernés

- `flake.nix` : input `lanzaboote`.
- `modules/nixos/hardware/boot.nix` : `boot.lanzaboote`, `sbctl`, `/etc/sbctl/sbctl.conf`.
- `home/shell.nix` : fonction `nixsecureboot-check`, appelée par `nixrebuild`, `nixboot` et `nixupdate`.
