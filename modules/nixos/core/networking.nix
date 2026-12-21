{ pkgs, ... }:

{
  networking.hostName = "nixos";
  networking.networkmanager = {
    enable = true;
    plugins = [ pkgs.networkmanager-openvpn ];

    # Désactive l'économie d'énergie Wi-Fi par défaut : elle peut provoquer du
    # jitter et des micro-coupures, quelle que soit la carte
    # (iw dev <interface> get power_save).
    # Clé attendue par NetworkManager : [connection] wifi.powersave=2.
    # Les anciennes clés « [connection.wifi-powersave-off] type/powersave »
    # étaient ignorées avec un avertissement au démarrage de NM.
    settings = {
      "connection"."wifi.powersave" = 2; # 0 = défaut, 1 = activé, 2 = désactivé
    };
  };

  # NetworkManager.conf ne touche que les connexions créées ensuite : ce
  # service aligne aussi les profils Wi-Fi déjà enregistrés.
  systemd.services.wifi-powersave-off = {
    description = "Désactive l'économie d'énergie des profils Wi-Fi";
    wantedBy = [ "multi-user.target" ];
    after = [ "NetworkManager.service" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${pkgs.writeShellScript "wifi-powersave-off" ''
        set -euo pipefail
        uuids=$(${pkgs.networkmanager}/bin/nmcli -t -f UUID,TYPE connection show \
          | ${pkgs.gnugrep}/bin/grep ':802-11-wireless$' \
          | ${pkgs.coreutils}/bin/cut -d: -f1 || true)
        for uuid in $uuids; do
          ${pkgs.networkmanager}/bin/nmcli connection modify "$uuid" 802-11-wireless.powersave 2
        done
      ''}";
    };
  };
}
