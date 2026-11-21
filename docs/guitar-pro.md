# Guitar Pro 8 sur NixOS (via Wine)

## Pourquoi Wine ?

Guitar Pro 8 n'est publié par Arobas Music que pour **Windows et macOS** (aucune version Linux native). Le fichier
`~/Downloads/guitar-pro-soundbank-full.exe` est un installeur **Inno Setup** (PE32 32 bits, ~1 Go) qui contient
Guitar Pro 8 et la banque de sons RSE. Wine est donc la voie la plus simple et la plus fidèle.

Wine-staging (`wineWow64Packages.staging`, 32+64 bits) et Winetricks sont déjà présents dans la configuration
(modules et `home/ableton.nix`). Le module `home/guitar-pro.nix` ajoute, sur le même modèle qu'Ableton :

- un prefix Wine **dédié** : `~/.wineguitarpro` (les prefixes `~/.wine` et `~/.wineableton` restent intacts) ;
- `guitar-pro-install` : prépare le prefix (`wineboot`, VC++ 2022, polices) puis lance l'installeur ;
- `guitar-pro` : lance l'application en retrouvant l'exécutable installé et traduit les chemins de fichiers en `Z:\...` ;
- une entrée « Guitar Pro 8 » dans le menu des applications ;
- le type MIME `application/x-guitarpro` et l'association par défaut pour `*.gp`, `*.gpx`, `*.gp3`… `*.gptc`.

## Portée

Le module **n'installe pas Guitar Pro** : Nix ne peut pas packager de façon reproductible un installeur Windows
propriétaire de 1 Go. L'installation reste une étape manuelle unique. Tout ce qui l'entoure est déclaratif.

## Installation (une seule fois)

1. Appliquer la configuration (voir la procédure dans le message d'accompagnement), puis attendre la fin du rebuild.
2. Ouvrir un terminal **dans la session graphique** (Plasma ou Sway : Wine a besoin de `DISPLAY`/`Xwayland`).
3. Lancer :

   ```bash
   guitar-pro-install
   ```

   L'installeur est pris par défaut dans `~/Downloads/guitar-pro-soundbank-full.exe`. Pour un autre chemin :

   ```bash
   guitar-pro-install /chemin/vers/guitar-pro-soundbank-full.exe
   ```

4. Suivre l'assistant Inno Setup (langue, dossier, etc.). La banque de sons est incluse dans l'installeur :
   aucun téléchargement supplémentaire n'est nécessaire.
5. Vérifier le chemin de l'exécutable créé par l'installateur ; le lanceur le cherche automatiquement :

   ```bash
   find ~/.wineguitarpro/drive_c -iname 'guitarpro*.exe'
   ```

   Si le chemin diffère de `guitarProExe` dans `home/guitar-pro.nix`, ajuster cette valeur.

6. Lancer l'application :

   ```bash
   guitar-pro
   ```

   ou via le raccourci « Guitar Pro 8 » dans le menu d'applications.

## Utilisation courante

```bash
guitar-pro                          # démarrer
guitar-pro ~/MesTabs/song.gp5       # ouvrir une tablature directement
WINEDEBUG=+all guitar-pro           # diagnostic
```

Le prefix peut être réinitialisé sans toucher au reste du système :

```bash
rm -rf ~/.wineguitarpro
guitar-pro-install
```

## Icône du raccourci

Le raccourci utilise l'icône générique `audio-x-generic`. Pour une vraie icône, extraire l'`.ico` de l'installation
avec `icoutils` (à ajouter au besoin) puis la copier dans `~/.local/share/icons/hicolor/256x256/apps/guitar-pro.png`,
et remplacer `icon` dans `home/guitar-pro.nix` par `guitar-pro`.

## Polices et lissage

Guitar Pro 8 dessine son interface avec Qt/DirectWrite. Les valeurs par défaut de Wine
(`FontSmoothingType=1`, `FontSmoothingGamma=0`) produisent un texte crénelé, difficile à lire en petit.
Le module applique donc, à l'installation, les réglages ClearType validés pour GP8
(cf. <https://github.com/bottlesdevs/Bottles/issues/3833>) dans `HKCU\Control Panel\Desktop` :

```text
FontSmoothing        = "2"
FontSmoothingType    = 2        (ClearType)
FontSmoothingGamma   = 1400     (0x578)
FontSmoothingOrientation = 1    (RGB)
```

Sur une installation déjà faite, réappliquer sans réinstaller puis **relancer Guitar Pro**
(Wine ne met pas à jour le lissage d'un processus déjà démarré) :

```bash
guitar-pro-fix-fonts
```

Équivalent manuel :

```bash
export WINEPREFIX=~/.wineguitarpro
wine reg add 'HKCU\Control Panel\Desktop' /v FontSmoothing /t REG_SZ /d 2 /f
wine reg add 'HKCU\Control Panel\Desktop' /v FontSmoothingType /t REG_DWORD /d 2 /f
wine reg add 'HKCU\Control Panel\Desktop' /v FontSmoothingGamma /t REG_DWORD /d 1400 /f
wine reg add 'HKCU\Control Panel\Desktop' /v FontSmoothingOrientation /t REG_DWORD /d 1 /f
```

Si le rendu reste anguleux sous Wayland, forcer le moteur GDI de Qt plutôt que DirectWrite
(à ajouter au lanceur si nécessaire) :

```bash
QT_QPA_PLATFORM='windows:nodirectwrite' guitar-pro
```

En dernier recours (polices remplacées par l'installeur, voir le ticket ci-dessus), renommer
`~/.wineguitarpro/drive_c/windows/Fonts` puis relancer : Wine retombera sur ses polices intégrées.

## Audio faible latence (ASIO)

Guitar Pro gère l'ASIO sur Windows. Sous Wine, le pilote est **WineASIO** : un driver ASIO qui parle à JACK.
Ici, JACK est fourni par PipeWire (`services.pipewire.jack.enable = true` dans
`modules/nixos/hardware/audio.nix`), donc aucun serveur JACK séparé n'est nécessaire et le reste du système
(PulseAudio/PipeWire) continue de fonctionner.

Le module `home/guitar-pro.nix` :

- recompile `wineasio` 1.3.0 de nixpkgs contre **le même Wine staging 11.8** que GP8 (l'ABI d'un driver Wine
  dépend de la version de Wine ; le paquet nixpkgs cible wine *stable* 11.0) ;
- fournit `guitar-pro-asio-setup` qui copie `wineasio64.dll` dans le prefix et l'enregistre avec `regsvr32`
  (l'exécutable de GP8 est bien 64 bits, le driver 64 bits suffit) ;
- fournit `guitar-pro-asio`, qui positionne `WINEDLLPATH` vers le `.so` du driver et `LD_LIBRARY_PATH` vers
  `pipewire.jack/lib` pour que `libjack.so.0` soit l'implémentation PipeWire (cf. wiki NixOS JACK) ;
- ajoute une entrée « Guitar Pro 8 (ASIO / faible latence) » dans le menu.

### Mise en route

```bash
# 1. activer le pilote dans le prefix (une seule fois)
guitar-pro-asio-setup

# 2. lancer la variante ASIO
guitar-pro-asio
```

Dans GP8 : **Options → Préférences → Audio** (ou « Sound »), choisir le pilote **ASIO**, le driver
**WineASIO**, 48 kHz, et un buffer de **128 ou 256 échantillons**. Le bouton de configuration du driver ouvre
`wineasio-settings` si vous voulez ajuster les entrées/sorties.

Le buffer par défaut est 256 frames (~5,3 ms à 48 kHz). Pour essayer plus bas :

```bash
WINEASIO_PREFERRED_BUFFERSIZE=128 guitar-pro-asio
```

Ne descendez pas en dessous de 128 sans savoir ce que votre interface supporte : un buffer non pris en charge
peut faire couper le serveur audio.

À noter : ce n'est pas un accès ASIO *direct* au matériel. Le chemin reste
`GP8 → WineASIO → JACK(PipeWire) → PipeWire → ALSA` : la latence dépend donc aussi du quantum du graphe PipeWire.
Si vous voulez réduire ce quantum pour tout le système (effet de bord possible sur les autres applications),
ajoutez par exemple à `modules/nixos/hardware/audio.nix` :

```nix
services.pipewire.extraConfig.pipewire."99-lowlatency".context.properties = {
  default.clock.rate = 48000;
  default.clock.quantum = 128;
  default.clock.min-quantum = 128;
  default.clock.max-quantum = 1024;
};
```

### Dépannage ASIO

| Symptôme | Piste |
|---|---|
| Aucun pilote ASIO dans GP8 | Relancer `guitar-pro-asio-setup` ; vérifier `grep -i wineasio ~/.wineguitarpro/system.reg`. |
| `regsvr32` échoue | Vérifier que `WINEDLLPATH` pointe vers `.../wineasio-1.3.0/lib/wine/x86_64-unix`. |
| WineASIO présent mais pas de son | Vérifier `LD_LIBRARY_PATH` (doit contenir `pipewire.jack/lib`) et `pactl info`. |
| Xruns / grésillements | Remonter à 256 ou 512 frames, fermer les applications gourmandes, vérifier que rtkit est actif (`security.rtkit.enable = true`). |
| GP8 plante au choix du driver | Tester avec `WINEDEBUG=+loaddll guitar-pro-asio` pour voir si `wineasio64.dll.so` se charge. |

Note : un noyau temps réel (`PREEMPT_RT`) améliorerait encore la latence, mais n'est pas nécessaire pour
l'usage courant.

## Réglages audio

Le système utilise PipeWire avec l'interface PulseAudio (`modules/nixos/hardware/audio.nix`), que Wine détecte
normalement tout seul. Si aucun son ne sort :

- vérifier `pactl info` et le volume du périphérique dans Plasma ;
- forcer le backend PulseAudio de Wine pour le prefix :

  ```bash
  WINEPREFIX=~/.wineguitarpro winetricks sound=pulse
  ```

- en dernier recours, utiliser ALSA (PipeWire fournit `alsa.so`) :

  ```bash
  WINEPREFIX=~/.wineguitarpro winetricks sound=alsa
  ```

La banque de sons RSE (les échantillons `.ogg` fournis par l'installeur) est indépendante du pilote audio : elle
fonctionne dès que Wine a une sortie audio.

## Dépannage

| Symptôme | Piste |
|---|---|
| « Guitar Pro executable not found in … » | L'installation n'a pas été faite ou l'exécutable est ailleurs : `find ~/.wineguitarpro/drive_c -iname 'guitarpro*.exe'`. Le lanceur cherche déjà récursivement. |
| Fenêtre noire / interface figée | Essayer `WINEDLLOVERRIDES="d3d11=disabled" guitar-pro`, puis `WINEDLLOVERRIDES="d3d11=n"`. |
| Erreur DLL `msvcp140.dll` / `vcruntime140.dll` | Relancer `WINEPREFIX=~/.wineguitarpro winetricks -q vcrun2022` (étape déjà incluse dans `guitar-pro-install`). |
| Polices minuscules / carrées | `guitar-pro-fix-fonts` puis relancer GP8 (voir section « Polices et lissage »). |
| L'installeur demande les droits admin | C'est normal (Inno Setup) : Wine n'a pas d'UAC, le prefix appartient à `louis`. Accepter et continuer. |
| Aucun son MIDI externe | Wine n'expose pas les ports MIDI matériels : utiliser la banque RSE intégrée. |
| Le `.gp` ne s'ouvre pas au double-clic | Vérifier `xdg-mime query default application/x-guitarpro` (doit répondre `guitar-pro.desktop`) et `gio mime application/x-guitarpro`. |

## Fichiers concernés

- `home/guitar-pro.nix` — configuration Home Manager (lanceurs, raccourci, MIME).
- `home/default.nix` — ajout de `./guitar-pro.nix` dans la liste des imports.
- `README.md` — mention de la section Guitar Pro 8.
- `docs/guitar-pro.md` — cette documentation.
