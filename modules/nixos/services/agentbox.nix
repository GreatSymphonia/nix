# Bac à sable agent : conteneur systemd-nspawn isolé (OpenCode, omnictl,
# kubectl, talosctl, ...). Commandes hôte, configuration et modèle de
# sécurité : docs/agentbox.md.

{ config, lib, pkgs, ... }:

let
  unstable = pkgs.unstable;
  omniUrl = "https://cedille.na-west-1.omni.siderolabs.io";

  agentKubeconfig = pkgs.writeShellScriptBin "agent-kubeconfig" ''
    #!/usr/bin/env bash
    set -euo pipefail

    cluster="''${1:-}"

    if [ -z "$cluster" ]; then
      echo "usage: agent-kubeconfig <cluster>" >&2
      exit 2
    fi

    dest="$HOME/.kube/config"
    mkdir -p "$HOME/.kube" "$HOME/.kube/cache"

    # Pas de --grant-type : kubelogin choisit authcode + callback localhost,
    # ce qui produit une URL ouvrable dans le navigateur de l'hôte.
    omnictl kubeconfig "$dest" \
      --cluster "$cluster" \
      --oidc-cache-base-dir "$HOME/.kube/cache/oidc-login" \
      --oidc-cache-isolation \
      --merge=false \
      --force

    # Ne jamais essayer d'ouvrir un navigateur depuis le conteneur : l'URL est
    # affichée dans le terminal, à ouvrir dans la session du propriétaire.
    if ! yq -e 'any(.users[].user.exec.args[]; . == "--skip-open-browser")' "$dest" >/dev/null 2>&1; then
      yq -y -i '(.users[] | select(.user.exec) | .user.exec.args) += ["--skip-open-browser"]' "$dest"
    fi

    echo "Kubeconfig écrit dans $dest"
    echo "Lancez 'kubectl get ns' : l'URL de connexion Omni s'affichera, à ouvrir dans votre navigateur."
  '';

  agentLogin = pkgs.writeShellScriptBin "agent-login" ''
    #!/usr/bin/env bash
    set -euo pipefail

    clusters=("$@")
    if (( ''${#clusters[@]} == 0 )); then
      IFS=',' read -r -a clusters <<< "''${AGENT_CLUSTERS:-k8s-shared}"
    fi

    echo "== Omni : connexion omnictl =="
    echo "== Ouvrez dans VOTRE navigateur l'URL affichée ci-dessous =="
    omnictl get clusters

    for cluster in "''${clusters[@]}"; do
      echo "== Kubeconfig Omni : $cluster =="
      agent-kubeconfig "$cluster"

      echo "== Talosconfig Omni : $cluster =="
      omnictl talosconfig "$HOME/.talos/config" \
        --cluster "$cluster" --merge=false --force
    done

    echo "== Pré-chauffage du token kubectl (OIDC) =="
    echo "== Ouvrez dans VOTRE navigateur l'URL affichée ci-dessous =="
    kubectl config get-contexts -o name | while read -r ctx; do
      echo "== Contexte kubectl : $ctx =="
      echo "== Ouvrez dans VOTRE navigateur l'URL affichée ci-dessous =="
      kubectl --context "$ctx" get ns || true
    done

    echo "OK : omnictl / kubectl / talosctl sont authentifiés DANS le conteneur."
    echo "Les tokens restent dans $HOME et ne sont jamais copiés sur l'hôte."
  '';

  # Installation de paquets dans le profil de l'utilisateur agent, sans root.
  # Le socket du daemon Nix de l'hôte est monté dans le conteneur, et
  # $HOME/.nix-profile/bin est déjà dans PATH via /etc/profile.
  agentInstall = pkgs.writeShellScriptBin "agent-install" ''
    #!/usr/bin/env bash
    set -euo pipefail

    if (( $# == 0 )); then
      echo "usage: agent-install <attribut nixpkgs> [attribut...]" >&2
      echo "exemple: agent-install jq ripgrep fd" >&2
      exit 2
    fi

    for attr in "$@"; do
      nix-env -f ${pkgs.path} -iA "$attr"
    done

    echo
    echo "Installé dans $HOME/.nix-profile (dans PATH pour les nouveaux shells)."
  '';

  opencodeSettings = pkgs.writeText "opencode-agent.json" (
    builtins.toJSON {
      autoupdate = false;
      theme = "system";
    }
  );
in
{
  boot.enableContainers = true;

  environment.systemPackages = [
    (pkgs.writeShellScriptBin "ocagent" ''
      #!/usr/bin/env bash
      set -euo pipefail

      unit="container@agentbox.service"

      if ! systemctl is-active --quiet "$unit"; then
        sudo systemctl start "$unit"
      fi

      case "''${1:-}" in
        ""|"--opencode")
          exec sudo machinectl shell agent@agentbox /bin/bash -lc \
            'cd "$HOME" && exec opencode'
          ;;
        --shell)
          exec sudo machinectl shell agent@agentbox
          ;;
        --stop)
          exec sudo systemctl stop "$unit"
          ;;
        *)
          echo "usage: ocagent [--opencode|--shell|--stop]" >&2
          exit 2
          ;;
      esac
    '')
  ];

  # Durcissement du service *hôte* qui lance systemd-nspawn (côté hôte uniquement).
  systemd.services."container@agentbox" = {
    serviceConfig = {
      ProtectSystem = "full";
      ProtectHome = true;
      PrivateTmp = true;
      NoNewPrivileges = true;
      RestrictSUIDSGID = true;
      ProtectKernelTunables = true;
      ProtectKernelModules = true;
      # Pas de ProtectControlGroups : systemd-nspawn doit pouvoir créer
      # /machine.slice/container@agentbox.service/payload.
      MemoryMax = "4G";
      CPUQuota = "200%";
    };
  };

  containers.agentbox = {
    autoStart = false;
    privateUsers = "pick";
    privateNetwork = false;
    ephemeral = false;
    restartIfChanged = true;

    # Capacités retirées en plus du jeu par défaut de systemd-nspawn.
    extraFlags = [
      "--no-new-privileges=yes"
      "--drop-capability=CAP_SYS_PTRACE"
      "--drop-capability=CAP_NET_RAW"
      "--drop-capability=CAP_MKNOD"
      "--drop-capability=CAP_SYS_CHROOT"
      "--drop-capability=CAP_DAC_READ_SEARCH"
      "--drop-capability=CAP_LINUX_IMMUTABLE"
      "--drop-capability=CAP_SETFCAP"
      "--setenv=OMNICONFIG=/etc/agentbox/omniconfig.yaml"
      "--setenv=BROWSER=echo"
      "--setenv=KUBECONFIG=/home/agent/.kube/config"
      "--setenv=KUBECACHEDIR=/home/agent/.kube/cache"
      "--setenv=AGENT_CLUSTERS=k8s-shared"
    ];

    bindMounts."/etc/agentbox/omniconfig.yaml" = {
      hostPath = "/var/lib/agentbox/omniconfig.yaml";
      isReadOnly = true;
    };

    # Les paquets de l'hôte (overlay + unstable) sont passés explicitement :
    # le conteneur évalue son propre nixpkgs, sans nos overlays.
    specialArgs = {
      agentUnstable = unstable;
      agentOmnictl = pkgs.omnictl;
      agentKubeconfig = agentKubeconfig;
      agentLogin = agentLogin;
      agentInstall = agentInstall;
    };

    config =
      { agentUnstable, agentOmnictl, agentKubeconfig, agentLogin, agentInstall, pkgs, lib, ... }:
      {
        system.stateVersion = "26.05";

        nixpkgs.config.allowUnfree = true;
        nix.settings.experimental-features = [
          "nix-command"
          "flakes"
        ];

        users.users.agent = {
          isNormalUser = true;
          uid = 1000;
          home = "/home/agent";
          createHome = true;
          shell = pkgs.bashInteractive;
        };

        environment.systemPackages =
          (with pkgs; [
            bashInteractive
            coreutils
            gnused
            gnugrep
            gawk
            findutils
            curl
            wget
            git
            gh
            forgejo-cli
            openssh
            gnupg
            vim
            nano
            less
            tmux
            fzf
            fd
            ripgrep
            jq
            yq
            kubectl
            kubelogin-oidc
            kubectx
            k9s
            kustomize
            kubernetes-helm
            (wrapHelm kubernetes-helm {
              plugins = with pkgs.kubernetes-helmPlugins; [
                helm-secrets
                helm-diff
                helm-s3
                helm-git
              ];
            })
            talosctl
            argocd
            istioctl
            velero
            cilium-cli
            stern
            terraform
            awscli2
            google-cloud-sdk
            azure-cli
            ansible
            ansible-lint
            unzip
            zip
            htop
            procps
            (python3.withPackages (
              py: with py; [
                requests
                pyyaml
                jinja2
              ]
            ))
          ])
          ++ [
            agentOmnictl
            agentUnstable.opencode
            agentKubeconfig
            agentLogin
            agentInstall
          ];

        # Identité git par défaut pour les commits faits depuis le conteneur.
        # Valeurs reprises de git config --global sur l'hôte.
        environment.etc."gitconfig".text = ''
          [user]
            name = Louis Raymond
            email = louis.raymond2017@gmail.com
        '';

        environment.etc."agentbox/omniconfig.yaml.example".text = ''
          contexts:
            agent:
              url: ${omniUrl}
              auth:
                siderov1:
                  identity: louis.raymond2001@gmail.com
          context: agent
        '';

        systemd.tmpfiles.rules = [
          "d /home/agent/.config 0700 agent agent - -"
          "d /home/agent/.config/opencode 0700 agent agent - -"
          "d /home/agent/.config/omni 0700 agent agent - -"
          "L+ /home/agent/.config/opencode/opencode.json - - - - ${opencodeSettings}"
          "d /home/agent/.kube 0700 agent agent - -"
          "d /home/agent/.kube/cache 0700 agent agent - -"
          "d /home/agent/.local 0700 agent agent - -"
          "d /home/agent/.local/share 0700 agent agent - -"
          "d /home/agent/workspace 0700 agent agent - -"
        ];

        programs.bash.enable = true;
      };
  };
}
