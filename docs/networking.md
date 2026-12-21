# Réseau — profils VPN

Les profils VPN ne vivent pas dans le dépôt : ils sont importés de
`~/Downloads` vers NetworkManager à chaque switch Home Manager
(`home/networkmanager.nix`).

## Backend et carte réseau

Le backend est NetworkManager (`modules/nixos/core/networking.nix`) : il gère
Wi-Fi, Ethernet et les VPN sans réglage propre à une carte.

Sous Sway, la liste des réseaux Wi-Fi vient de `nm-applet` dans le tray
(`home/sway/default.nix`), pas d'un module waybar. Si le menu est vide,
vérifier `nmcli general status` : `WIFI-HW missing` signifie que le noyau ne
voit aucune carte sans fil — `lspci -nn | grep -i network` et `rfkill list`
permettent de confirmer. Le pilote et le firmware seuls ne suffisent pas si la
carte n'est pas énumérée (redémarrage à froid, carte bien insérée, modèle PCIe
et non CNVi sur cette carte mère AMD).

Si le Bluetooth de la carte fonctionne (périphérique USB `8087:...`) mais
qu'aucun périphérique `0x8087` n'apparaît sur le bus PCI, la face Wi-Fi de la
carte n'est pas énumérée : `lspci -vv -s 00:02.2` montre alors le port GPP6
(bus 01) avec `Train+` mais `DLActive-`. Le pilote et les firmwares sont alors
hors de cause — vérifier l'insertion/contact de la carte ou la carte elle-même.

La carte Intel s'appuie sur le pilote du noyau (`iwlwifi` pour le Wi-Fi,
`e1000e`/`igc`/`igb` pour l'Ethernet) et sur les microcodes `linux-firmware`,
activés dans `modules/nixos/hardware/network-intel.nix`. Les anciens réglages
de la MT7922 (`mt7921e.disable_aspm`) ont été supprimés : ils ne s'appliquent
plus à cette carte.

## Profils importés

| Fichier source | Connexion | Type | Traitement particulier |
|---|---|---|---|
| `/home/louis/Downloads/Sysadmin-LanETS.ovpn` | `Sysadmin-LanETS` | OpenVPN | — |
| `/home/louis/Downloads/louis.conf` | `louis` | WireGuard | `AllowedIPs` réécrit : `0.0.0.0/0,::/0` → `10.0.21.0/24` (split tunneling local) |

## Mécanisme

À chaque activation Home Manager, après `writeBoundary` :

1. Le fichier source est copié (mode 600) dans
   `/home/louis/.netconfig/networkmanager/` (dossier 700).
2. Pour le profil WireGuard, la réécriture `AllowedIPs` est appliquée sur la
   copie.
3. `nmcli connection import` est lancé **seulement si une connexion du même
   nom n'existe pas déjà** ; la connexion importée est ensuite renommée en la
   connexion voulue.

Fichier source absent → import ignoré silencieusement (pas d'erreur, pas
d'effet).

## Rotation d'un profil

L'import est idempotent : si la connexion existe déjà, le nouveau fichier
n'est **pas** pris en compte. Pour appliquer un nouveau fichier (nouvelles
clés/certs) :

```bash
nmcli connection delete louis            # ou Sysadmin-LanETS
# remplacer le fichier dans ~/Downloads
nixrebuild                              # = sudo nixos-rebuild switch --flake /etc/nixos#nixos
```

Alternative : modifier le profil directement dans l'interface NetworkManager
(`nm-connection-editor`) — il est conservé au rebuild tant que la connexion
n'est pas supprimée.

## Fragilité assumée

Les chemins `~/Downloads` sont en dur : un profil disparu de Downloads
n'empêche pas le rebuild, mais la connexion devra être recréée (fichier +
`nmcli connection delete` + rebuild). À terme, déplacer les profils vers un
emplacement durable.

## Fichiers concernés

- `home/networkmanager.nix` : import des profils.
- `modules/nixos/core/networking.nix` : NetworkManager + plugin OpenVPN.
- `modules/nixos/hardware/network-intel.nix` : firmware et pilote de la carte Intel.
