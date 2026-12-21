{
  config,
  lib,
  pkgs,
  ...
}:

{
  # lanzaboote remplace le stub systemd-boot par une version signée pour le
  # Secure Boot avec nos clés (PK/KEK/db). Les clés vivent hors dépôt dans
  # /etc/secureboot (voir docs/secure-boot.md).
  boot.loader.systemd-boot.enable = lib.mkForce false;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.systemd-boot.configurationLimit = 5;

  boot.lanzaboote = {
    enable = true;
    pkiBundle = "/etc/secureboot";
  };

  # Pointe la CLI sbctl vers le même pkiBundle que lanzaboote, sinon elle
  # retombe sur son défaut /var/lib/sbctl.
  environment.systemPackages = [ pkgs.sbctl ];
  environment.etc."sbctl/sbctl.conf".text = ''
    keydir: ${config.boot.lanzaboote.pkiBundle}/keys
    guid: ${config.boot.lanzaboote.pkiBundle}/GUID
  '';

  boot.extraModulePackages = [ config.boot.kernelPackages.evdi ];
  boot.initrd.kernelModules = [ "evdi" ];

  # Une spécialisation = une entrée supplémentaire par génération dans le menu
  # systemd-boot / lanzaboote. L'entrée normale garde le noyau LTS (6.18,
  # défaut de nixos-26.05), la spécialisation « latest » démarre le même
  # système avec linuxPackages_latest (7.3).
  #
  # boot.loader.systemd-boot.configurationLimit = 5 garde les 5 dernières
  # générations : on obtient donc 5 entrées LTS + 5 entrées « latest »
  # sélectionnables au démarrage (les deux noyaux sont installés et signés
  # par lanzaboote dans /boot/EFI/Linux).
  specialisation.latest.configuration = {
    # Le module parent est hérité (inheritParentConfig = true) : les lignes
    # `extraModulePackages`/`initrd.kernelModules` ci-dessus sont réévaluées
    # avec ce kernelPackages, donc evdi est compilé pour le noyau latest.
    boot.kernelPackages = pkgs.linuxPackages_latest;

    # Regroupe les entrées « latest » sous un tri distinct dans le menu.
    boot.lanzaboote.sortKey = lib.mkForce "nixos-latest";
  };
}
