# Eden — émulateur Switch

Eden provient de `nixpkgs-unstable` (0.2.1 ; la branche `nixos-26.05` ne fournit que 0.1.1).
Le paquet est installé via l'overlay `pkgs/default.nix`, qui le force sur **XWayland**.

## Pourquoi `QT_QPA_PLATFORM=xcb`

Sur SwayFX, le plugin Qt 6 Wayland crée la fenêtre de rendu du jeu en `0x0`
(QTBUG-95817). Le moteur tourne (audio, menus, entrées) mais
`eglSwapBuffers` échoue avec `0x300d` (`EGL_BAD_SURFACE`) : aucun frame n'est
présenté, la fenêtre reste noire et Eden affiche `Game: 0 FPS / Frame: n/a ms`.

Le wrapper `eden` de l'overlay pose `QT_QPA_PLATFORM=xcb` : Eden passe par X11
(Xwayland, `DISPLAY=:0`) et le rendu fonctionne, aussi bien en Vulkan qu'en
OpenGL. Le bureau reste en Wayland, seul Eden est concerné.

## Vérification

```bash
# pas de "Could not create wl_egl_window with size 0x0" ni d'eglSwapBuffers 0x300d
journalctl -b --no-pager _COMM=eden | grep -iE 'wl_egl_window|eglSwapBuffers'

# la fenêtre de jeu porte le nom du jeu et le backend (RADV / RadeonSI)
swaymsg -t get_tree | grep -i 'eden'
```

## Manette

Le Lic Pro Controller est un clone Switch qui ne se bonde pas. BlueZ 5.86
rejette sinon la connexion HIDP (`Rejected connection from !bonded device`) et
aucune manette n'apparaît dans `/dev/input`. Le réglage est dans
`modules/nixos/hardware/bluetooth.nix` :

```nix
input.General.ClassicBondedOnly = false;
```

Vérifier avec `bluetoothctl devices Connected` et `ls -l /dev/input/js0`.

## Dépannage

- Si l'image redevient noire : vérifier que `eden` résout bien vers
  `/etc/profiles/per-user/louis/bin/eden` (le wrapper), pas vers le binaire
  nu de nixpkgs.
- Ne pas désactiver le wrapper pour « tester Wayland » : le bug est reproductible
  à chaque lancement.
- Le cache de shaders vit dans `~/.local/share/eden/shader` ; Ne pas le supprimer
  sauf corruption avérée (Smash Bros. Ultimate met plusieurs minutes à le remplir).
