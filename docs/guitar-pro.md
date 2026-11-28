# Guitar Pro 8 (Wine)

Guitar Pro 8 n'existe que pour Windows et macOS. Il tourne ici dans le prefix Wine dédié `~/.wineguitarpro`.

- `guitar-pro-install` — crée le prefix, installe VC++ 2022 et les polices, puis lance l'installeur.
- `guitar-pro` — lance l'application (ou ouvre une tablature passée en argument).
- `guitar-pro-fix-fonts` — réapplique le lissage ClearType après une réinstallation.

## Limite de latence

Avec la chaîne actuelle **Wine → PipeWire → ALSA**, la latence minimale utilisable est d'environ
**512 échantillons (~10,7 ms à 48 kHz)**. GP8 normalise à 1024 toute valeur inférieure à 512 : il n'est pas
possible de descendre plus bas avec cette toolchain, quel que soit le réglage système.

Pour jouer avec une chaîne d'effets sans délai perceptible, utiliser **Guitarix** (voir `docs/guitarix.md`) ;
Guitar Pro reste utilisé pour lire et éditer les tablatures.
