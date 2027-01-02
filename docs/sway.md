# Sway / SwayFX

Deux sessions Wayland coexistent, avec la même base de configuration
(`home/sway/`) : **Sway** (vanilla, légère) et **SwayFX** (effets visuels).
Le choix se fait dans la liste de sessions du greeter (SDDM).

## Différences entre les deux sessions

| | Sway | SwayFX |
|---|---|---|
| Effets | non | blur, ombres, coins arrondis, assombrissement des fenêtres inactives |
| Waybar | barre fixe (haut de DP-9) | barre flottante (marges, coins arrondis, translucidité) |
| Écrans | `output` statiques (EDID + repli DP) | `kanshi` bascule automatiquement dock/undock (EDID + repli DP) |
| Menu scratchpad | non | `Meta+Ctrl+Next` (fenêtres cachées) |
| Garde-fou waybar | service `waybar-watchdog` (`swaymsg reload`) | superviseur dédié (relance waybar, log dans `$XDG_RUNTIME_DIR/waybar-swayfx.log`) |

Le lanceur SwayFX exporte `QT_QPA_PLATFORMTHEME=kde` et pointe
`XDG_CONFIG_DIRS` vers `~/.config/kdedefaults` pour garder le thème Qt/KDE
(Dolphin, Kate, …) et les couleurs de Plasma ; la config dédiée est générée
dans `~/.config/swayfx/config` (dérivée de la config Sway : eDP-1 non
désactivé, waybar remplacée par le superviseur).

## Démons KDE sous Sway / SwayFX

`home/kde-nonplasma.nix` neutralise l'**activation D-Bus** de `org.kde.kded6`
et de `org.freedesktop.impl.portal.desktop.kde` dès que
`XDG_CURRENT_DESKTOP` vaut `sway`/`swayfx` (ou que `SWAYFX_SESSION=1`). Ces
variables sont poussées dans l'environnement d'activation D-Bus par la
session, donc le filtre s'applique à **toute** application KDE et à **tout**
type de fichier : ni Dolphin, ni Ark, ni Kate ne peuvent faire démarrer un
démon KDE « par-dessus » Sway. En session Plasma, le wrapper exécute le vrai
binaire — rien ne change.

Pourquoi : kded6 charge le module `gtkconfig`, qui prend la propriété de
`_XSETTINGS_S0` sur Xwayland. Ce changement de réglages global provoquait une
rafale de `SIGSEGV` (`error 14`, callback `GFileMonitor` sautant dans une page
non mappée) dans waybar, Zen, `nm-applet`, `pasystray`, `blueman`, `udiskie` et
`xdg-desktop-portal-gtk`. Les backtraces et la récurrence après
`nixos-rebuild switch` (le GC du store supprime les anciens chemins) pointent
vers des processus graphiques démarrés avec une génération Nix périmée ; un
changement de réglages suffit à les faire sauter. **Après un
`nixos-rebuild switch`, se déconnecter et se reconnecter** reste recommandé
pour repartir avec des processus frais.

Le garde-fou `waybar-watchdog` (Sway vanilla) et le superviseur de
`home/swayfx.nix` relancent waybar ; ce dernier efface `WAYLAND_SOCKET` (fd
transmis par sway à son enfant direct, invalide pour le petit-fils waybar)
pour éviter la boucle « Bar need to run under Wayland ».

## Raccourcis (parité KDE)

`$mod` = `Meta`.

| Raccourci | Action | Équivalent KDE |
|---|---|---|
| `Meta` (seul) | lanceur (wofi) | KRunner |
| `Alt+F1` | lanceur | « activate application launcher » |
| `Meta+L` | verrouiller | `Meta+L` |
| `Alt+Tab` / `Alt+Shift+Tab` | fenêtre suivante/précédente (toutes les fenêtres) | Walk Through Windows |
| `Meta+flèches` | déplacer le focus (curseur replacé en bas-droite) | — |
| `Meta+Shift+flèches` | déplacer la fenêtre | Quick Tile |
| `Meta+PgUp` | plein écran | Window Maximize |
| `Meta+PgDown` / `Meta+Shift+PgDown` | scratchpad / rappeler | (Window Minimize) |
| `Meta+1…0` | workspace 1…10 | task manager entry 1/2/3 |
| `Meta+Shift+1…0` | déplacer la fenêtre vers le workspace | — |
| `Meta+Return` / `Ctrl+Alt+T` | terminal (Ghostty) | — |
| `Meta+E` | Dolphin | — |
| `Meta+B` | Gestionnaire Bluetooth (Blueman) | — |
| `Alt+F4` | fermer la fenêtre | Alt+F4 |
| `Meta+Shift+Space` | flottant/tuilé | — |
| `Meta+R` | mode redimensionnement (flèches, Échap) | — |
| `Ctrl+Alt+Del` | menu de session (verrouiller/suspendre/déconnexion/redémarrer/éteindre) | Leave… |
| `Meta+Shift+S` | menu SSH (hôtes de `~/.ssh/config`) | — |
| `Meta+Shift+V` | menu VS Code (dossiers récents locaux) | — |
| `Meta+V` | historique du presse-papiers | `Win+V` |
| `Print` / `Meta+Print` / `Shift+Print` | capture plein écran / zone (Spectacle : grim+slurp+swappy) | — |
| `XF86*` (volume, luminosité, média) | identiques aux touches multimédias | — |

## Écrans

Mapping 1:1 de la disposition KDE : gauche (0,0), centre (1920,0, porte la
barre waybar), droite (3840,0), chacun en 1920×1080 à son taux natif EDID.

Le dock Thunderbolt en MST **ré-alloue les numéros de connecteur à chaque
rebranchage à chaud** sans réutiliser les numéros libérés (observé :
`DP-9/10/11` → `DP-12/13/14` au même boot). Les écrans sont donc ciblés par
leur identifiant EDID stable `"fabricant modèle serial"` (relevé via
`swaymsg -t get_outputs`), avec les noms `DP-xx` du boot à froid en repli :

| Position | Identifiant EDID | Repli DP |
|---|---|---|
| gauche | `LG Electronics LG FULL HD 0x00065351` | `DP-11` (75 Hz) |
| centre (waybar) | `LG Electronics LG FHD 406TFVB08015` | `DP-9` (100 Hz) |
| droite | `LG Electronics LG FULL HD 0x00065359` | `DP-10` (75 Hz) |

La waybar utilise son propre champ `output` (elle ignore `bar { output }` de
sway) : `[identifiant centre, "DP-9"]`.

L'écran interne `eDP-1` est **désactivé par défaut** (setup : laptop docké,
capot fermé). Le réactiver :

```bash
swaymsg output eDP-1 enable
```

En session SwayFX, `kanshi` automatise la bascule : profil `docked`
(identifiants EDID, eDP-1 éteint) puis `docked-dp` (repli DP-11/9/10) quand
le dock est branché, profil `undocked` (eDP-1 allumé, scale 1.25) sinon.
kanshi exige que le profil liste exactement autant d'outputs que de têtes
connectées (4 en docké, 1 en undocked) : pendant l'énumération MST, aucun
profil ne s'applique jusqu'à ce que le nombre d'écrans soit stable.

`kanshi` tourne comme service `systemd --user` (`kanshi.service`, conditionné
à `WAYLAND_DISPLAY` + `SWAYFX_SESSION=1`, attaché à `sway-session.target`),
et non plus en `exec` de la config sway : Sway ignore les `exec` au
`swaymsg reload`, ce qui laissait l'ancien démon tourner avec son fichier de
config `/nix/store` périmé. Après un `nixos-rebuild switch`, relancer le
démon avec `systemctl --user restart kanshi` (pas besoin de redémarrer SwayFX).

## Icône batterie (waybar)

- **Clic molette** : désactive/réactive la veille automatique (verrouillage +
  dpms de `swayidle`). L'inhibition passe par une fenêtre factice invisible
  (`idle-inhibitor-dummy`, `inhibit_idle open`) — l'icône passe au jaune tant
  que la veille est inhibée.
- **Clic gauche** : cycle des profils d'alimentation
  (`power-profiles-daemon` : balanced → performance → power-saver).
- Tooltip : capacité, statut, profil d'alimentation, état de la veille.

## Presse-papiers

`cliphist` capture l'historique en tâche de fond ; `Meta+V` ouvre le menu
wofi (lecture seule) — équivalent de `Win+V`.

## Notifications

`swaync` remplace mako : centre de notifications avec historique (équivalent
du centre Plasma). Dans la waybar, clic gauche sur l'icône = panneau
d'historique, clic droit = mode « Ne pas déranger ».

## Audio / réseau / Bluetooth

Les applets `nm-applet`, `pasystray` et `blueman-applet` tournent comme des
services `exec` avec un vrai menu interactif au clic (tray waybar) —
équivalent des applets Plasma.

Pour l'appairage, la waybar affiche aussi un module `custom/bluetooth`
(icône + nombre d'appareils connectés) dont le clic ouvre **Blueman Manager**
(`blueman-manager`) : recherche, code PIN, confiance et connexion dans une
vraie fenêtre. Le même gestionnaire s'ouvre avec `Meta+B`.

## Verrouillage / veille

- `swayidle` : verrouillage à 5 min, écran éteint à 10 min ; verrouillage
  avant chaque sommeil.
- `swaylock` : thème Catppuccin, authentification PAM (service PAM déclaré
  dans `modules/nixos/desktop/sway.nix`).
- Périphériques amovibles : montage automatique + icône de tray via `udiskie`
  (équivalent du « device notifier » Plasma ; requiert `services.udisks2`).

## Fichiers concernés

- `home/kde-nonplasma.nix` : activation D-Bus des démons KDE neutralisée hors Plasma.
- `home/sway/` : session vanilla (config, waybar, wofi, notifications, verrouillage, veille).
- `home/swayfx.nix` : config SwayFX dérivée (waybar flottante, kanshi, menu scratchpad, superviseur waybar).
- `modules/nixos/desktop/sway.nix` / `swayfx.nix` : session greeter, PAM, udisks2.
- `pkgs/sway-scripts.nix` : scripts (menus, focus, batterie, captures, profil d'alimentation).
