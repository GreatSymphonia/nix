{ lib, pkgs, ... }: {
  home.packages = with pkgs; [
    ghostty

    kdePackages.kate
    dbeaver-bin # client SQL universel

    kdePackages.filelight # visualiseur d'espace disque
    kdePackages.kcalc
    kdePackages.yakuake
    kdePackages.partitionmanager

    satisfactorymodmanager
    zed
    unstable.antigravity-ide # IDE agentique Google (suit nixpkgs-unstable)
    ansible-lint
    fastfetch
    slack
    onlyoffice-desktopeditors
    teams-for-linux
    kicad
    kubectl
    kubernetes-helm
    filezilla
    prismlauncher
    google-cloud-sdk
    nextcloud-client
    pandoc-xelatex
    texlive.combined.scheme-full
    parted
    grub2_efi
    dosfstools
    element-desktop
    eden

    (wrapHelm kubernetes-helm {
      plugins = with pkgs.kubernetes-helmPlugins; [
        helm-secrets
        helm-diff
        helm-s3
        helm-git
      ];
    })

    sonar-scanner-cli

    forgejo-cli

    kubelogin-oidc
    talosctl

    omnictl
    nil

    # Environnement Python personnalisé pour Louis
    (lib.hiPrio (
      python3.withPackages (
        python-pkgs: with python-pkgs; [
          pandas
          requests
          ansible
          ansible-core
          ansible-lint
          scapy
          pillow
        ]
      )
    ))

    dusklight
  ];

  programs.ghostty = {
    enable = true;

    settings = {
      background = "1e1e2e";
      background-opacity = 0.8;
      background-blur-radius = 20;
      foreground = "cdd6f4";
      cursor-color = "f5e0dc";
      selection-background = "585b70";
      selection-foreground = "cdd6f4";

      palette = [
        "0=#45475a"
        "1=#f38ba8"
        "2=#a6e3a1"
        "3=#f9e2af"
        "4=#89b4fa"
        "5=#f5c2e7"
        "6=#94e2d5"
        "7=#bac2de"
        "8=#585b70"
        "9=#f38ba8"
        "10=#a6e3a1"
        "11=#f9e2af"
        "12=#89b4fa"
        "13=#f5c2e7"
        "14=#94e2d5"
        "15=#a6adc8"
      ];

      font-family = "FiraCode Nerd Font";
      font-size = 13;
      window-decoration = true;
      cursor-style = "block";
      shell-integration = "bash";
    };
  };
}
