# OpenCode CLI + desktop, provider OmniRoute. Voir docs/opencode.md.

{ config, pkgs, ... }:
{
  programs.opencode = {
    enable = true;
    package = pkgs.unstable.opencode;

    settings = {
      autoupdate = false;

      provider.omniroute = {
        npm = "@ai-sdk/openai-compatible";
        name = "OmniRoute";
        options = {
          baseURL = "https://omniroute.etsmtl.club/v1";
          apiKey = "{file:${config.xdg.configHome}/opencode/omniroute.key}";
        };
        models = {
          "auto".name = "Auto-Combo";
          "qwen4:35b-a3b-mq4-xts" = {
            name = "Qwen 4 Hipfire";
            limit = {
              context = 200000;
              output = 16384;
            };
          };
        };
      };
    };

    tui.theme = "system";

    extraPackages = with pkgs; [ git ripgrep fd ];
  };

  home.packages = [ pkgs.unstable.opencode-desktop ];

  xdg.mimeApps.defaultApplications."x-scheme-handler/opencode" = "ai.opencode.desktop.desktop";
}