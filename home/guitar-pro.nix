# Guitar Pro 8 sous Wine (prefix dédié). L'installation manuelle est décrite
# dans docs/guitar-pro.md. Sur le motif de home/ableton.nix.

{
  config,
  lib,
  pkgs,
  ...
}:

let
  wine = pkgs.wineWow64Packages.staging; # 32+64-bit, wine-staging branch
  winePrefix = "${config.home.homeDirectory}/.wineguitarpro";
  guitarProExe = "${winePrefix}/drive_c/Program Files/Arobas Music/Guitar Pro 8/GuitarPro.exe";

  # GP8 rend ses polices via DirectWrite : ClearType + gamma 0x578 (ticket Bottles #3833).
  fontSmoothingCommands = ''
    ${wine}/bin/wine reg add 'HKCU\Control Panel\Desktop' /v FontSmoothing /t REG_SZ /d 2 /f > /dev/null
    ${wine}/bin/wine reg add 'HKCU\Control Panel\Desktop' /v FontSmoothingType /t REG_DWORD /d 2 /f > /dev/null
    ${wine}/bin/wine reg add 'HKCU\Control Panel\Desktop' /v FontSmoothingGamma /t REG_DWORD /d 1400 /f > /dev/null
    ${wine}/bin/wine reg add 'HKCU\Control Panel\Desktop' /v FontSmoothingOrientation /t REG_DWORD /d 1 /f > /dev/null
  '';

  guitarProInstall = pkgs.writeShellScriptBin "guitar-pro-install" ''
    set -euo pipefail

    INSTALLER="''${1:-$HOME/Downloads/guitar-pro-soundbank-full.exe}"

    if [ ! -f "$INSTALLER" ]; then
      echo "Installeur introuvable : $INSTALLER" >&2
      echo "Usage : guitar-pro-install [chemin/vers/guitar-pro-soundbank-full.exe]" >&2
      exit 1
    fi

    export WINEPREFIX="${winePrefix}"
    export WINEARCH=win64
    export WINEDEBUG=-all
    export PATH="${wine}/bin:${pkgs.winetricks}/bin:$PATH"

    if [ ! -d "$WINEPREFIX/drive_c" ]; then
      echo ">>> Création du prefix Wine dédié : $WINEPREFIX"
      WINEDLLOVERRIDES="mscoree,mshtml=" ${wine}/bin/wineboot --init
    fi

    echo ">>> Lissage des polices (ClearType)"
    ${fontSmoothingCommands}

    echo ">>> Dépendances Windows (Visual C++ 2022, polices)"
    ${pkgs.winetricks}/bin/winetricks -q vcrun2022 || true
    ${pkgs.winetricks}/bin/winetricks -q corefonts || true

    echo ">>> Installation de Guitar Pro 8 (assistant graphique, ~1 Go)"
    ${wine}/bin/wine "$INSTALLER"

    echo
    echo "Terminé. Lance Guitar Pro avec : guitar-pro"
  '';

  guitarPro = pkgs.writeShellScriptBin "guitar-pro" ''
    set -euo pipefail

    export WINEPREFIX="${winePrefix}"
    export WINEDEBUG="''${WINEDEBUG:--all}"

    exec_path="${guitarProExe}"

    if [ ! -f "$exec_path" ]; then
      exec_path="$(find "$WINEPREFIX/drive_c" -maxdepth 6 -iname 'guitarpro*.exe' -print -quit 2>/dev/null || true)"
    fi

    if [ -z "$exec_path" ]; then
      echo "Guitar Pro executable not found in $WINEPREFIX" >&2
      echo "Installe Guitar Pro dans $WINEPREFIX d'abord (voir docs/guitar-pro.md)." >&2
      exit 1
    fi

    # Les chemins Unix passés en argument sont traduits en Z:\... pour Wine.
    args=()
    for arg in "$@"; do
      case "$arg" in
        /*) args+=("Z:$(${pkgs.coreutils}/bin/realpath "$arg")") ;;
        *) args+=("$arg") ;;
      esac
    done

    exec ${wine}/bin/wine "$exec_path" "''${args[@]}"
  '';

  guitarProFixFonts = pkgs.writeShellScriptBin "guitar-pro-fix-fonts" ''
    set -euo pipefail

    export WINEPREFIX="${winePrefix}"

    echo ">>> Lissage des polices (ClearType) pour $WINEPREFIX"
    ${fontSmoothingCommands}
    echo "Terminé. Relance Guitar Pro pour voir l'effet."
  '';
in
{
  home.packages = [
    guitarProInstall
    guitarPro
    guitarProFixFonts
    wine
    pkgs.winetricks
  ];

  # Guitar Pro n'a pas de type MIME standard dans shared-mime-info.
  xdg.dataFile."mime/packages/guitar-pro.xml".text = ''
    <?xml version="1.0" encoding="UTF-8"?>
    <mime-info xmlns="http://www.freedesktop.org/standards/shared-mime-info">
      <mime-type type="application/x-guitarpro">
        <comment>Tablature Guitar Pro</comment>
        <sub-class-of type="application/octet-stream"/>
        <glob pattern="*.gp"/>
        <glob pattern="*.gpx"/>
        <glob pattern="*.gp3"/>
        <glob pattern="*.gp4"/>
        <glob pattern="*.gp5"/>
        <glob pattern="*.gp7"/>
        <glob pattern="*.gptc"/>
      </mime-type>
    </mime-info>
  '';

  home.activation.guitarProMimeDatabase = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    $DRY_RUN_CMD ${pkgs.shared-mime-info}/bin/update-mime-database $VERBOSE_ARG ${config.xdg.dataHome}/mime
  '';

  xdg.desktopEntries.guitar-pro = {
    name = "Guitar Pro 8";
    genericName = "Éditeur de tablatures";
    comment = "Lire et éditer des tablatures Guitar Pro (via Wine)";
    exec = "guitar-pro %f";
    icon = "audio-x-generic";
    type = "Application";
    terminal = false;
    categories = [ "AudioVideo" "Audio" "Music" ];
    mimeType = [ "application/x-guitarpro" ];
    settings = {
      StartupNotify = "true";
      StartupWMClass = "guitarpro.exe";
    };
  };

  xdg.mimeApps.enable = true;
  xdg.mimeApps.defaultApplications."application/x-guitarpro" = [ "guitar-pro.desktop" ];
}
