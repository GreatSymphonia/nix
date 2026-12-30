{ config, lib, pkgs, ... }:
{
  programs.java = {
    enable = true;
    package = lib.hiPrio pkgs.temurin-bin-21;
  };

  programs.firefox.enable = true;
  programs.steam.enable = true;
  programs.wireshark = {
    enable = true;
    dumpcap.enable = true;
    usbmon.enable = true;
    package = pkgs.wireshark;
  };
  programs.obs-studio = {
    enable = true;
    plugins = with pkgs.obs-studio-plugins; [
      wlrobs
      obs-backgroundremoval
      obs-pipewire-audio-capture
      obs-vaapi
      obs-gstreamer
      obs-vkcapture
    ];
  };
  programs.virt-manager.enable = true;

  nixpkgs.config.allowUnfree = true;

  # Permet les paquets non-free pour root (nix shell, nix-env, etc.)
  environment.etc."root/.config/nixpkgs/config.nix".text = ''
    { allowUnfree = true; }
  '';

  services.mullvad-vpn = {
    enable = true;
    package = pkgs.mullvad-vpn;
  };

  environment.systemPackages = (with pkgs; [
    file
    vim
    nmap
    arp-scan
    mtr
    iw
    tcpdump

    # Outils de diagnostic système (matériel, CPU, réseau, stockage, perf)
    pciutils
    usbutils
    lshw
    hwinfo
    dmidecode
    cpuid
    hwloc
    numactl
    lm_sensors
    powertop
    ethtool
    wavemon
    smartmontools
    nvme-cli
    hdparm
    sysstat
    iotop
    atop
    lsof
    gdb
    ltrace
    zip

    netcat
    whois
    iperf3
    openssl
    bandwhich
    sslscan
    gh
    nixd
    vault
    bind
    traceroute
    wget
    curl
    git
    fprintd
    kdePackages.plasma-thunderbolt
    screen
    ripgrep
    unstable.clonehero
    unstable.vesktop
    yarg
    wireguard-tools
    zen-browser
    krita
    gimp
    inkscape
    pcsx2
    dolphin-emu
    wineWow64Packages.stable
    winetricks
    temurin-bin-8
    temurin-bin-11
    unzip
    cargo
    luarocks
    go
    musescore
    muse-sounds-manager
    chromium

    (python3.withPackages (
      python-pkgs: with python-pkgs; [
        pandas
        requests
        ansible
        ansible-core
        ansible-lint
        scapy
        pillow
      ]
    ))

    # Runtime Vulkan accessible depuis un shell simple (loader, ICDs Mesa, diagnostic)
    vulkan-loader
    vulkan-tools
    (pkgs.runCommand "vulkan-icd" {} ''
      mkdir -p "$out/share/vulkan"
      ln -s ${config.hardware.graphics.package}/share/vulkan/icd.d "$out/share/vulkan/icd.d"
    '')
  ]) ++ [
    # Outils liés au noyau en cours (perf/turbostat/cpupower)
    config.boot.kernelPackages.perf
    config.boot.kernelPackages.turbostat
    config.boot.kernelPackages.cpupower
  ];
}
