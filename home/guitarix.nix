# Guitarix : ampli simulateur libre (GPL-3.0), utilisé pour le monitoring
# guitare à faible latence via JACK/PipeWire. Guitar Pro reste pour les tabs.

{ pkgs, ... }:

let
  # Sur NixOS, les clients JACK doivent charger libjack.so.0 depuis
  # pipewire.jack (voir wiki NixOS, section JACK).
  guitarixJack = pkgs.writeShellScriptBin "guitarix-jack" ''
    set -eu
    export LD_LIBRARY_PATH="${pkgs.pipewire.jack}/lib''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    exec ${pkgs.guitarix}/bin/guitarix "$@"
  '';
in
{
  home.packages = [
    pkgs.guitarix
    guitarixJack
  ];
}
