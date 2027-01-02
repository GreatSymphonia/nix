# Session SwayFX : même base que Sway + effets, waybar flottante, bascule
# d'écrans via kanshi, menu scratchpad. Voir docs/sway.md.

{
  config,
  lib,
  pkgs,
  ...
}:

let
  swaycfg = config.wayland.windowManager.sway;
  waybarPkg = config.programs.waybar.package;

  # Identifiants stables (fabricant modèle serial) relevés via
  # `swaymsg -t get_outputs`. Le dock Thunderbolt MST ré-alloue des numéros
  # DP-xx à chaque rebranchage à chaud (9/10/11 -> 12/13/14 -> ...), donc
  # kanshi cible ces identifiants en priorité, avec un profil de repli sur
  # les noms DP-xx du boot à froid.
  screenLeft   = "LG Electronics LG FULL HD 0x00065351"; # ex-DP-11 -> DP-14, 75 Hz
  screenCenter = "LG Electronics LG FHD 406TFVB08015";   # ex-DP-9  -> DP-12, 100 Hz
  screenRight  = "LG Electronics LG FULL HD 0x00065359"; # ex-DP-10 -> DP-13, 75 Hz
  asText =
    v:
    if v == null then
      ""
    else if lib.isString v then
      v
    else
      builtins.readFile v;

  # --- Waybar dédié à SwayFX ------------------------------------------------
  waybarFxConfig = pkgs.writeText "waybar-swayfx.json" (
    builtins.toJSON [
      (
        config.programs.waybar.settings.mainBar
        // {
          margin = "6 8 0 8"; # barre flottante
        }
      )
    ]
  );

  waybarFxStyle = pkgs.writeText "waybar-swayfx.css" ''
    ${asText config.programs.waybar.style}

    window#waybar {
      background-color: alpha(@base, 0.65);
      border: 1px solid alpha(@surface2, 0.6);
      border-radius: 12px;
    }
    #custom-battery,
    #custom-bluetooth,
    #custom-notification,
    #tray,
    #clock {
      background-color: alpha(@surface0, 0.6);
      border-radius: 8px;
    }
  '';

  # Superviseur : relance waybar s'il meurt (pause de 2 s), sans toucher à sway,
  # et journalise sa sortie dans $XDG_RUNTIME_DIR/waybar-swayfx.log.
  # SwayFX ne tue pas le `swaybar_command` précédent au `swaymsg reload` :
  # chaque reload laissait un superviseur + une waybar en plus. On garde donc
  # un seul superviseur via un pidfile (et flock pour sérialiser la prise de
  # main), en terminant l'ancien avant de repartir avec la config courante.
  waybarFx = pkgs.writeShellScript "waybar-swayfx" ''
    runtime="''${XDG_RUNTIME_DIR:-/tmp}"
    log="$runtime/waybar-swayfx.log"
    pidfile="$runtime/waybar-swayfx.pid"
    lockfile="$runtime/waybar-swayfx.lock"
    child=""

    cleanup() {
      if [ -n "$child" ]; then
        kill "$child" 2>/dev/null || true
      fi
      if [ -f "$pidfile" ] && [ "$(cat "$pidfile" 2>/dev/null)" = "$$" ]; then
        rm -f "$pidfile"
      fi
      exit 0
    }
    trap cleanup TERM INT EXIT

    exec {lockfd}>"$lockfile"
    ${pkgs.util-linux}/bin/flock -x "$lockfd"
    if [ -f "$pidfile" ]; then
      old=$(cat "$pidfile" 2>/dev/null || true)
      if [ -n "$old" ] && [ "$old" != "$$" ] && kill -0 "$old" 2>/dev/null; then
        # Le trap de l'ancien superviseur tue sa propre waybar.
        kill "$old" 2>/dev/null || true
        for _ in $(seq 1 20); do
          kill -0 "$old" 2>/dev/null || break
          sleep 0.1
        done
        kill -KILL "$old" 2>/dev/null || true
      fi
    fi
    printf '%s\n' "$$" > "$pidfile"
    # Ne pas transmettre le fd de verrou à waybar (sinon un superviseur tué
    # avec SIGKILL laisserait le verrou détenu par son enfant).
    exec {lockfd}>&-

    # sway transmet un fd WAYLAND_SOCKET à son enfant direct (ce script).
    # waybar est un petit-fils : conserver WAYLAND_SOCKET lui fait utiliser un
    # fd inexistant au lieu de WAYLAND_DISPLAY, et il sort en boucle avec
    # « Bar need to run under Wayland » (cf. $XDG_RUNTIME_DIR/waybar-swayfx.log).
    unset WAYLAND_SOCKET
    if [ -z "''${WAYLAND_DISPLAY:-}" ]; then
      echo "WAYLAND_DISPLAY absent : waybar ne peut pas démarrer" >>"$log"
      exit 1
    fi

    while true; do
      ${waybarPkg}/bin/waybar -c ${waybarFxConfig} -s ${waybarFxStyle} "$@" >>"$log" 2>&1 &
      child=$!
      wait "$child" || true
      sleep 2
    done
  '';

  # --- Menu scratchpad -------------------------------------------------------
  scratchpadMenu = pkgs.writeShellScriptBin "scratchpad-menu" ''
    set -euo pipefail
    dummy="idle-inhibitor-dummy"
    entries=$(${pkgs.sway}/bin/swaymsg -t get_tree | ${pkgs.jq}/bin/jq -r --arg d "$dummy" '
      .. | objects | select(.type? == "workspace" and .name == "__i3_scratch")
      | .floating_nodes[]?
      | select(.name != $d)
      | "\(.id)  \(.app_id // .window_properties.class // "?") — \(.name)"')
    if [ -z "$entries" ]; then
      ${pkgs.libnotify}/bin/notify-send "Scratchpad" "Aucune fenêtre cachée"
      exit 0
    fi
    choice=$(printf '%s\n' "$entries" | ${pkgs.wofi}/bin/wofi --dmenu --prompt "Scratchpad" --width 600 --height 300)
    [ -n "$choice" ] || exit 0
    id=$(printf '%s' "$choice" | ${pkgs.gawk}/bin/awk '{print $1}')
    ${pkgs.sway}/bin/swaymsg "[con_id=$id] scratchpad show"
  '';

  # --- Ta config sway actuelle, adaptée pour la session SwayFX --------------
  dropLine =
    pattern: text:
    lib.concatStringsSep "\n" (
      builtins.filter (l: builtins.match pattern l == null) (lib.splitString "\n" text)
    );

  dropLines = patterns: text:
    builtins.foldl' (acc: p: dropLine p acc) text patterns;

  # On retire les lignes `output "DP-xx"` statiques de la base Sway :
  # positions et modes sont désormais appliqués par kanshi, quel que soit le
  # numéro de connecteur du dock. On garde en revanche `eDP-1 disable` :
  # sans elle, un `swaymsg reload` réactiverait l'écran interne (kanshi, déjà
  # sur le profil `docked`, ne réapplique rien sans changement de têtes).
  base = dropLines [
    "[[:space:]]*output \"DP-(9|10|11)\"[[:space:]]+position.*"
  ] (
    builtins.replaceStrings [ "swaybar_command waybar" ] [ "swaybar_command ${waybarFx}" ]
      swaycfg.extraConfig
  );

  fxExtra = ''

    # ======================= SwayFX (session dédiée) =========================

    # Intégration systemd (équivalent de ce que home-manager ajoute à la config
    # sway vanilla) + marqueur de session, lu par la condition du watchdog.
    exec "${pkgs.dbus}/bin/dbus-update-activation-environment --systemd DISPLAY WAYLAND_DISPLAY SWAYSOCK XDG_CURRENT_DESKTOP XDG_SESSION_TYPE SWAYFX_SESSION=1; ${pkgs.systemd}/bin/systemctl --user start sway-session.target"

    corner_radius 10
    gaps inner 6
    gaps outer 2

    blur disable
    blur_xray disable
    blur_passes 3
    blur_radius 5
    blur_noise 0.02
    blur_brightness 1.0
    blur_contrast 1.0
    blur_saturation 1.1

    shadows enable
    shadows_on_csd disable
    shadow_blur_radius 20
    shadow_offset 0 4
    shadow_color #00000080
    shadow_inactive_color #00000040

    default_dim_inactive 0.12
    dim_inactive_colors.unfocused #000000FF
    dim_inactive_colors.urgent    #900000FF

    layer_effects "waybar" {
      blur disable;
      blur_ignore_transparent enable;
      shadows enable;
      corner_radius 12;
    }
    layer_effects "launcher" {
      blur disable;
      blur_ignore_transparent enable;
      shadows enable;
      corner_radius 12;
    }
    layer_effects "swaync-notification-window" {
      blur disable;
      blur_ignore_transparent enable;
    }
    layer_effects "swaync-control-center" {
      blur disable;
      blur_ignore_transparent enable;
      shadows enable;
    }

    for_window [app_id="pavucontrol"]          floating enable
    for_window [app_id="nm-connection-editor"] floating enable

    bindsym $mod+Ctrl+Next exec ${scratchpadMenu}/bin/scratchpad-menu
  '';
in
{
  xdg.configFile."swayfx/config".text = base + fxExtra;

  # --- Profils d'écrans (kanshi, service systemd --user) --------------------
  # Lancé via `exec` dans la config sway, kanshi n'était jamais redémarré par
  # `swaymsg reload` (sway ignore les `exec` en reload) : le vieux démon
  # continuait avec son ancien fichier /nix/store figé. En service attaché à
  # sway-session.target, `systemctl --user restart kanshi` applique la nouvelle
  # config à chaud.
  # kanshi n'active un profil que si son nombre d'outputs égale exactement
  # celui des têtes connectées : 4 en docké, 1 en undocked. Le premier profil
  # dont tous les outputs matchent l'emporte, d'où l'ordre : identifiants EDID
  # d'abord, noms DP-xx en repli.
  services.kanshi = {
    enable = true;
    systemdTarget = "sway-session.target";
    settings = [
      {
        profile.name = "docked";
        profile.outputs = [
          { criteria = "eDP-1"; status = "disable"; }
          {
            criteria = screenLeft;
            status = "enable";
            position = "0,0";
            mode = "1920x1080@74.973Hz";
          }
          {
            criteria = screenCenter;
            status = "enable";
            position = "1920,0";
            mode = "1920x1080@100Hz";
          }
          {
            criteria = screenRight;
            status = "enable";
            position = "3840,0";
            mode = "1920x1080@74.973Hz";
          }
        ];
      }
      {
        profile.name = "docked-dp";
        profile.outputs = [
          { criteria = "eDP-1"; status = "disable"; }
          {
            criteria = "DP-11";
            status = "enable";
            position = "0,0";
            mode = "1920x1080@74.973Hz";
          }
          {
            criteria = "DP-9";
            status = "enable";
            position = "1920,0";
            mode = "1920x1080@100Hz";
          }
          {
            criteria = "DP-10";
            status = "enable";
            position = "3840,0";
            mode = "1920x1080@74.973Hz";
          }
        ];
      }
      {
        profile.name = "undocked";
        profile.outputs = [
          {
            criteria = "eDP-1";
            status = "enable";
            scale = 1.25;
          }
        ];
      }
    ];
  };

  # Sans effet hors session SwayFX (la variable n'y existe pas) : dans SwayFX,
  # c'est le superviseur ci-dessus qui relance waybar, sans `swaymsg reload`.
  systemd.user.services.waybar-watchdog.Unit.ConditionEnvironment = "!SWAYFX_SESSION";

  # kanshi ne doit tourner que dans la session SwayFX (Sway vanilla garde ses
  # `output` statiques, Plasma utilise kscreen).
  systemd.user.services.kanshi.Unit.ConditionEnvironment = lib.mkForce [
    "WAYLAND_DISPLAY"
    "SWAYFX_SESSION=1"
  ];
}
