{
  lib,
  ...
}:

{
  # MediaTek MT7922 (pilote mt7921e) : l'ASPM PCIe est la cause principale des
  # déconnexions, du jitter et des "chip reset failed" sur cette puce.
  # Le paramètre est disponible dans le noyau 6.18 :
  #   /sys/module/mt7921e/parameters/disable_aspm  ->  N par défaut
  boot.kernelParams = [
    "mt7921e.disable_aspm=1"
  ];

  # Filet de sécurité : applique aussi le paramètre au chargement du module,
  # au cas où le paramètre de la ligne de commande serait ignoré.
  boot.extraModprobeConfig = ''
    options mt7921e disable_aspm=1
  '';

  # Garde les firmwares redistributeurs (MT7922, microcode AMD) dans
  # /run/current-system/firmware. Déjà à true, posé en mkDefault pour mémoire.
  hardware.enableRedistributableFirmware = lib.mkDefault true;
}
