# Bloque l'activation D-Bus des démons KDE dans les sessions Sway/SwayFX.
#
# kded6 (activé par n'importe quelle app KDE : Dolphin, Ark, Kate…) charge le
# module `gtkconfig`, qui prend la propriété de `_XSETTINGS_S0` sur Xwayland.
# Ce changement de réglages global fait crasher en rafale les processus GLib
# démarrés avant le dernier `nixos-rebuild switch` (callbacks GIO/dconf vers
# des bibliothèques démappées après GC du store). Voir docs/sway.md.
#
# Le garde-fou est général : il ne dépend ni du type de fichier, ni de
# l'application associée. Il teste uniquement la session. `XDG_CURRENT_DESKTOP`
# et `SWAYFX_SESSION` sont poussés dans l'environnement d'activation D-Bus par
# les sessions Sway (voir home/swayfx.nix). En session Plasma, le vrai binaire
# est exécuté : le comportement de Plasma reste inchangé.

{ pkgs, ... }:
let
  guard =
    name: bin:
    pkgs.writeShellScript "not-in-sway-${name}" ''
      case "''${XDG_CURRENT_DESKTOP:-}" in
        sway | swayfx) exit 0 ;;
      esac
      [ "''${SWAYFX_SESSION:-}" = 1 ] && exit 0
      exec ${bin} "$@"
    '';
in
{
  # Ces fichiers dans $XDG_DATA_HOME/dbus-1/services écrasent les services
  # système du même nom (dbus-broker consulte d'abord le répertoire utilisateur).
  xdg.dataFile."dbus-1/services/org.kde.kded6.service".text = ''
    [D-BUS Service]
    Name=org.kde.kded6
    Exec=${guard "kded6" "${pkgs.kdePackages.kded}/bin/kded6"}
  '';

  xdg.dataFile."dbus-1/services/org.freedesktop.impl.portal.desktop.kde.service".text = ''
    [D-BUS Service]
    Name=org.freedesktop.impl.portal.desktop.kde
    Exec=${guard "kde-portal" "${pkgs.kdePackages.xdg-desktop-portal-kde}/libexec/xdg-desktop-portal-kde"}
  '';
}
