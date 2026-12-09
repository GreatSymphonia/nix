{ ... }:

{
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
    settings = {
      General = {
        Experimental = true;
        FastConnectable = true;
      };
      Policy.AutoEnable = true;
    };

    # Le Lic Pro Controller (clone de manette Switch) ne se bond pas : sans
    # ça BlueZ 5.86 rejette la connexion HIDP avec "Rejected connection from
    # !bonded device" et aucune manette n'apparaît dans /dev/input.
    input.General.ClassicBondedOnly = false;
  };
}
