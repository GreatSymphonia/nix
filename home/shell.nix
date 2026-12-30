{ pkgs, ... }: {
  programs.bash = {
    enable = true;

    historySize = 10000;
    historyFileSize = 20000;
    historyControl = [
      "ignoredups"
      "ignorespace"
      "erasedups"
    ];

    shellAliases = {
      ".." = "cd ..";
      "..." = "cd ../..";
      ll = "eza -la --icons --group-directories-first";
      ls = "eza --icons --group-directories-first";
      tree = "eza --tree --icons";
      df = "df -h";
      du = "du -sh";
      nixupdate = "sudo nix flake update --flake /etc/nixos && sudo nixos-rebuild switch --flake /etc/nixos#nixos && nixsecureboot-check";
      nixcleanup = "sudo nix-collect-garbage -d";
      nixrebuild = "sudo nixos-rebuild switch --flake /etc/nixos#nixos && nixsecureboot-check";
      nixboot = "sudo nixos-rebuild boot --flake /etc/nixos#nixos && nixsecureboot-check";
      nixtest = "sudo nixos-rebuild test --flake /etc/nixos#nixos";
      nixcheck = "sudo nixos-rebuild build --flake /etc/nixos#nixos --show-trace";
      nixgit = "sudo sh -c 'cd /etc/nixos && git add -A && git commit -m ''wip'''";
      nixpush = "sudo sh -c 'cd /etc/nixos && git push'";
      hmcheck = "sudo nixos-rebuild build --flake /etc/nixos#nixos";
      hmrebuild = "sudo nixos-rebuild switch --flake /etc/nixos#nixos";
      codenix = "sudo -E code /etc/nixos --no-sandbox --user-data-dir=/home/louis/vscode-sudo";
    };

    initExtra = ''
      eval "$(fzf --bash)"

      # Bac à sable agent : pré-authentifie omnictl / kubectl / talosctl
      # DANS le conteneur. Les URL de login s'affichent ici, dans VOTRE
      # session : le navigateur et les tokens personnels restent hors du conteneur.
      agentlogin() {
        if ! systemctl is-active --quiet container@agentbox.service; then
          sudo systemctl start container@agentbox.service
        fi
        sudo systemd-run --machine=agentbox --uid=agent --pipe --wait --setenv=HOME=/home/agent --setenv=PATH=/run/current-system/sw/bin:/run/wrappers/bin --setenv=OMNICONFIG=/etc/agentbox/omniconfig.yaml --setenv=BROWSER=echo --setenv=AGENT_CLUSTERS=k8s-shared --setenv=KUBECONFIG=/home/agent/.kube/config --setenv=KUBECACHEDIR=/home/agent/.kube/cache /run/current-system/sw/bin/agent-login "$@"
      }
      export PATH="$HOME/.local/bin:$PATH"

      # Overrides de commandes : shells interactifs uniquement.
      if [[ $- == *i* ]]; then
        alias grep='grep --color=auto'
        alias cat='bat --paging=never'
        alias ccat='/run/current-system/sw/bin/cat'
      fi

      # SonarQube — charge le token depuis un fichier local hors-git (chmod 600).
      # Créer le fichier avec: install -Dm600 /dev/stdin ~/.config/sonar-scanner/token <<< "TON_TOKEN"
      if [ -r "$HOME/.config/sonar-scanner/token" ]; then
        export SONAR_TOKEN="$(<"$HOME/.config/sonar-scanner/token")"
      fi

      # Vérifie après chaque rebuild que les fichiers de boot NixOS sont bien
      # signés (lanzaboote les signe automatiquement à l'activation) et que
      # la chaîne Secure Boot de Windows (bootmgfw.efi, signé Microsoft) est
      # toujours reconnue par le db enrôlé avec `sbctl enroll-keys --microsoft`.
      nixsecureboot-check() {
        if ! command -v sbctl >/dev/null 2>&1; then
          echo "sbctl n'est pas installé, secure-boot pas encore configuré (voir doc secure-boot)." >&2
          return 0
        fi
        echo "== Vérification Secure Boot (NixOS + Windows) sur /boot =="
        sudo sbctl verify
      }

      enixcfg() {
        local arg="$1"
        local subcmd="$1"

        case "$arg" in
          mod/*)                    subcmd="$arg" ;;
          module/*|modules/*)       subcmd="mod/''${arg#*/}" ;;
          mod|module|modules)       subcmd="" ;;
        esac

        case "$subcmd" in
          ""|main)      sudo -E micro /etc/nixos/hosts/nixos/default.nix ;;
          home)         sudo -E micro /etc/nixos/home/default.nix ;;
          shell)        sudo -E micro /etc/nixos/home/shell.nix ;;
          flake)        sudo -E micro /etc/nixos/flake.nix ;;
          lock)         sudo -E micro /etc/nixos/flake.lock ;;
          git)          sudo -E micro /etc/nixos/home/git.nix ;;
          editors)      sudo -E micro /etc/nixos/home/editors.nix ;;
          apps)         sudo -E micro /etc/nixos/home/apps.nix ;;
          theme)        sudo -E micro /etc/nixos/home/theme.nix ;;
          mod/boot)     sudo -E micro /etc/nixos/modules/nixos/hardware/boot.nix ;;
          mod/locale)   sudo -E micro /etc/nixos/modules/nixos/core/locale.nix ;;
          mod/net)      sudo -E micro /etc/nixos/modules/nixos/core/networking.nix ;;
          mod/desktop)  sudo -E micro /etc/nixos/modules/nixos/desktop/plasma.nix ;;
          mod/audio)    sudo -E micro /etc/nixos/modules/nixos/hardware/audio.nix ;;
          mod/bt)       sudo -E micro /etc/nixos/modules/nixos/hardware/bluetooth.nix ;;
          mod/user)     sudo -E micro /etc/nixos/modules/nixos/core/users.nix ;;
          mod/packages) sudo -E micro /etc/nixos/modules/nixos/packages.nix ;;
          mod/nix)      sudo -E micro /etc/nixos/modules/nixos/core/nix.nix ;;
          mod/virt)     sudo -E micro /etc/nixos/modules/nixos/services/virtualisation.nix ;;
          mod/flatpak)  sudo -E micro /etc/nixos/modules/nixos/services/flatpak.nix ;;
          mod/sway)     sudo -E micro /etc/nixos/modules/nixos/desktop/sway.nix ;;
          mod/swayfx)   sudo -E micro /etc/nixos/modules/nixos/desktop/swayfx.nix ;;
          mod/printer)  sudo -E micro /etc/nixos/modules/nixos/hardware/printer-brother-ql570.nix ;;
          *)            echo -E "Sous-commandes: main home shell flake lock git editors apps theme | Modules: mod/<boot|locale|net|desktop|audio|bt|user|packages|nix|virt|flatpak|sway|swayfx|printer>" ;;
        esac
      }

      _enixcfg_complete() {
        local cur="''${COMP_WORDS[COMP_CWORD]}"
        local core_cmds="main home shell flake lock git editors apps theme mod/"
        local mod_cmds="mod/boot mod/locale mod/net mod/desktop mod/audio mod/bt mod/user mod/packages mod/nix mod/virt mod/flatpak mod/sway mod/swayfx mod/printer"

        if [[ "''${cur}" == mod/* ]]; then
          COMPREPLY=($(compgen -W "$mod_cmds" -- "''${cur}"))
        else
          COMPREPLY=($(compgen -W "$core_cmds $mod_cmds" -- "''${cur}"))
        fi
      }
      complete -F _enixcfg_complete enixcfg
    '';
  };

  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };

  programs.starship = {
    enable = true;
    settings = {
      format = "$directory$git_branch$git_status$nix_shell$cmd_duration$line_break$character";
      character = {
        success_symbol = "[❯](bold green)";
        error_symbol = "[❯](bold red)";
      };
      directory = {
        style = "bold blue";
        truncation_length = 4;
      };
      git_branch.style = "bold purple";
      git_status.style = "bold red";
      nix_shell = {
        symbol = "❄️ ";
        style = "bold cyan";
      };
    };
  };
  programs.readline = {
    enable = true; # génère ~/.inputrc
    variables = {
      show-all-if-ambiguous = true;
      completion-ignore-case = true;
      menu-complete-display-prefix = true;
    };
    bindings = {
      "\\t" = "menu-complete";               # Tab
      "\\e[Z" = "menu-complete-backward";    # Shift+Tab
      "\\e[A" = "history-search-backward";   # flèche haut
      "\\e[B" = "history-search-forward";    # flèche bas
    };
  };
}
