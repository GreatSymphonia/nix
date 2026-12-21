{
  ...
}:

{
  # Carte réseau Intel (Wi-Fi iwlwifi ou Ethernet e1000e/igc/igb) : les
  # microcodes viennent de linux-firmware. Sans cette option ils ne sont pas
  # exposés dans /run/current-system/firmware et le pilote ne peut pas
  # initialiser la carte.
  hardware.enableRedistributableFirmware = true;

  # iwlwifi est normalement chargé automatiquement via le modalias PCI, mais
  # le déclarer ici garantit sa disponibilité dès le boot pour une carte
  # Wi-Fi Intel. C'est sans effet pour une carte Ethernet, dont le pilote
  # spécifique est chargé automatiquement.
  boot.kernelModules = [ "iwlwifi" ];
}
