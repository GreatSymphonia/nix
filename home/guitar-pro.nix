# Guitar Pro 8 sous Wine. Guitar Pro n'est publié que pour Windows et macOS :
# l'installation manuelle et les notes sont dans docs/guitar-pro.md.
# Calqué sur le motif de home/ableton.nix (prefix dédié + lanceur + MIME).

{
  config,
  lib,
  pkgs,
  ...
}:

let
  wine = pkgs.wineWow64Packages.staging; # 32+64-bit, wine-staging branch
  winePrefix = "${config.home.homeDirectory}/.wineguitarpro";

  # L'installeur dépose l'exécutable ici ; le lanceur cherche aussi plus bas
  # si Arobas change de chemin ou de version.
  guitarProExe = "${winePrefix}/drive_c/Program Files/Arobas Music/Guitar Pro 8/GuitarPro.exe";

  # nixpkgs compile wineasio contre wine "stable" ; l'ABI étant propre à Wine,
  # on le recompile contre le même staging que GP8 (build vérifié en 11.8).
  wineasio = pkgs.wineasio.override {
    wineWow64Packages = pkgs.wineWow64Packages // {
      stable = wine;
    };
  };
  wineasioDllDir = "${wineasio}/lib/wine/x86_64-windows";
  wineasioSoDir = "${wineasio}/lib/wine/x86_64-unix";

  # GP8 rend ses polices via DirectWrite : les valeurs par défaut de Wine
  # (Type=1, Gamma=0) donnent un texte crénelé. ClearType + gamma 0x578
  # corrige le rendu (voir docs/guitar-pro.md, ticket Bottles #3833).
  fontSmoothingCommands = ''
    ${wine}/bin/wine reg add 'HKCU\Control Panel\Desktop' /v FontSmoothing /t REG_SZ /d 2 /f > /dev/null
    ${wine}/bin/wine reg add 'HKCU\Control Panel\Desktop' /v FontSmoothingType /t REG_DWORD /d 2 /f > /dev/null
    ${wine}/bin/wine reg add 'HKCU\Control Panel\Desktop' /v FontSmoothingGamma /t REG_DWORD /d 1400 /f > /dev/null
    ${wine}/bin/wine reg add 'HKCU\Control Panel\Desktop' /v FontSmoothingOrientation /t REG_DWORD /d 1 /f > /dev/null
  '';

  # Préparation du prefix et lancement de l'installeur (à faire une fois).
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
      # mscoree/mshtml= évite les invites Mono/Gecko, inutiles pour GP8 (Qt/C++).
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

  # Lancement courant : retrouve l'exécutable installé dans le prefix.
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

  # Réappliquer le lissage sur un prefix déjà installé, sans réinstaller.
  guitarProFixFonts = pkgs.writeShellScriptBin "guitar-pro-fix-fonts" ''
    set -euo pipefail

    export WINEPREFIX="${winePrefix}"

    echo ">>> Lissage des polices (ClearType) pour $WINEPREFIX"
    ${fontSmoothingCommands}
    echo "Terminé. Relance Guitar Pro pour voir l'effet."
  '';

  # Enregistrer le pilote ASIO dans le prefix (une fois). wineasio-register
  # d'amont cherche des chemins Debian : on fait l'équivalent ici, en passant
  # le .so Unix à regsvr32 comme le fait le script amont.
  guitarProAsioSetup = pkgs.writeShellScriptBin "guitar-pro-asio-setup" ''
    set -euo pipefail

    export WINEPREFIX="${winePrefix}"
    export WINEDEBUG=-all
    export WINEDLLPATH="${wineasioSoDir}''${WINEDLLPATH:+:$WINEDLLPATH}"

    echo ">>> Enregistrement de WineASIO dans $WINEPREFIX"
    ${pkgs.coreutils}/bin/install -Dm644 "${wineasioDllDir}/wineasio64.dll" \
      "$WINEPREFIX/drive_c/windows/system32/wineasio64.dll"
    ${wine}/bin/wine regsvr32 "${wineasioSoDir}/wineasio64.dll.so"

    echo "Terminé. Lance Guitar Pro avec : guitar-pro-asio"
  '';

  # Lancement avec le pilote ASIO. wineasio charge libjack.so.0 à l'exécution :
  # on lui donne l'implémentation PipeWire-JACK (wiki NixOS JACK).
  guitarProAsio = pkgs.writeShellScriptBin "guitar-pro-asio" ''
    set -euo pipefail

    export WINEPREFIX="${winePrefix}"
    export WINEDLLPATH="${wineasioSoDir}''${WINEDLLPATH:+:$WINEDLLPATH}"
    export LD_LIBRARY_PATH="${pkgs.pipewire.jack}/lib''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"

    export WINEASIO_CLIENT_NAME="GuitarPro"
    export WINEASIO_NUMBER_INPUTS="2"
    export WINEASIO_NUMBER_OUTPUTS="2"
    export WINEASIO_CONNECT_TO_HARDWARE="1"
    export WINEASIO_FIXED_BUFFERSIZE="0"
    export WINEASIO_PREFERRED_BUFFERSIZE="''${WINEASIO_PREFERRED_BUFFERSIZE:-256}"

    exec ${guitarPro}/bin/guitar-pro "$@"
  '';
in
{
  home.packages = [
    guitarProInstall
    guitarPro
    guitarProFixFonts
    guitarProAsioSetup
    guitarProAsio
    wineasio
    wine
    pkgs.winetricks
  ];

  # Guitar Pro n'a pas de type MIME standard dans shared-mime-info : on le déclare.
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
    icon = "audio-x-generic"; # placeholder ; voir docs/guitar-pro.md pour une vraie icône
    type = "Application";
    terminal = false;
    categories = [
      "AudioVideo"
      "Audio"
      "Music"
    ];
    mimeType = [ "application/x-guitarpro" ];
    settings = {
      StartupNotify = "true";
      StartupWMClass = "guitarpro.exe";
    };
  };

  # Variante ASIO : pas de mimeType pour ne pas voler l'association par défaut.
  xdg.desktopEntries."guitar-pro-asio" = {
    name = "Guitar Pro 8 (ASIO / faible latence)";
    genericName = "Éditeur de tablatures";
    comment = "Guitar Pro 8 avec le pilote ASIO (WineASIO sur PipeWire-JACK)";
    exec = "guitar-pro-asio %f";
    icon = "audio-x-generic";
    type = "Application";
    terminal = false;
    categories = [
      "AudioVideo"
      "Audio"
      "Music"
    ];
    settings = {
      StartupNotify = "true";
      StartupWMClass = "guitarpro.exe";
    };
  };

  xdg.mimeApps.enable = true;
  xdg.mimeApps.defaultApplications."application/x-guitarpro" = [ "guitar-pro.desktop" ];
}
