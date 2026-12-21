{ inputs }:
final: prev:
let
  system = final.stdenv.hostPlatform.system;

  unstable = import inputs.nixpkgs-unstable {
    inherit system;
    config.allowUnfree = true;
  };
in
{
  inherit unstable;

  # Le cloud-hypervisor 53.1 du canal stable est marqué insecure
  # (GHSA-v7p5-939x-236r, exfiltration de fichiers de l'hôte via QCOW2).
  # Le module libvirtd câble pkgs.cloud-hypervisor en dur pour virtchd :
  # on substitue la version 55.0 d'unstable, déjà présente dans le flake.
  cloud-hypervisor = unstable.cloud-hypervisor;

  zen-browser = inputs.zen-browser.packages.${system}.default;

  brother-ql570 = final.callPackage ./brother-ql570 {
    brotherQl570Sources = {
      cupswrapper = inputs.brother-ql570-src + "/cupswrapper-ql570-src-1.1.1-1";
      lpr = inputs.brother-ql570-src + "/ql570lpr-1.0.1-0.i386";
    };
  };

  # libServiceCore.so utilise zlibVersion mais n'a pas d'entrée DT_NEEDED pour
  # libz.so.1, ce qui provoque "undefined symbol: zlibVersion" au démarrage.
  # On ajoute la dépendance manquante avant autoPatchelfHook.
  muse-sounds-manager = prev.muse-sounds-manager.overrideAttrs (old: {
    preFixup = (old.preFixup or "") + ''
      patchelf --add-needed libz.so.1 $out/bin/libServiceCore.so
    '';
  });

  # omnictl : suit nixpkgs-unstable (pas de pin) ; mise à jour par
  # `nix flake update` + rebuild.
  omnictl = unstable.omnictl;

  # Eden 0.2.1 : le plugin Qt 6 Wayland crée la fenêtre de rendu en 0x0
  # (QTBUG-95817). eglSwapBuffers échoue alors avec EGL_BAD_SURFACE (0x300d)
  # et aucune image n'est présentée : écran noir, 0 FPS, audio et menus actifs.
  # Forcer XCB (XWayland) contourne le bug avec Vulkan comme avec OpenGL.
  eden = final.symlinkJoin {
    name = "eden-xcb";
    paths = [ final.unstable.eden ];
    nativeBuildInputs = [ final.makeWrapper ];
    postBuild = ''
      rm -f "$out/bin/eden"
      makeWrapper ${final.unstable.eden}/bin/eden $out/bin/eden --set QT_QPA_PLATFORM xcb
    '';
  };

  sway-scripts = import ./sway-scripts.nix { pkgs = final; };
  dusklight = final.callPackage ./dusklight.nix { };
  pandoc-xelatex = final.callPackage ./pandoc-xelatex.nix { };
}
