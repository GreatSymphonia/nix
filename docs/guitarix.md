# Guitarix — monitoring guitare à faible latence

Guitarix est un ampli simulateur **libre (GPL-3.0)**. Il sert à jouer avec les effets en direct, avec la
Scarlett Solo en entrée/sortie via JACK/PipeWire. Guitar Pro reste utilisé pour les tablatures.

## Lancement

```bash
guitarix-jack
```

Dans Guitarix : choisir le backend **JACK** (Input/Output → JACK), puis connecter les ports de la Scarlett
(`alsa_input.usb-Focusrite...` vers l'entrée de Guitarix, et la sortie de Guitarix vers
`alsa_output.usb-Focusrite...`) avec `qjackctl`, `pw-link` ou le gestionnaire de connexions de PipeWire.

Le lanceur `guitarix-jack` ajoute `pipewire.jack/lib` à `LD_LIBRARY_PATH` : nécessaire sur NixOS pour que
`libjack.so.0` soit l'implémentation PipeWire plutôt que celle d'un serveur JACK absent.

## Vérification

```bash
pw-dump 2>/dev/null | grep -i -m3 guitarix
pw-top    # surveillance des xruns / quantum
```
