{
  config,
  pkgs,
  lib,
  spr ? null,
  ...
}:

let
  commonPkgs = import ./common-pkgs.nix { inherit pkgs; };
  personalPkgs = import ./personal-pkgs.nix { inherit pkgs; };
  workPkgs = import ./work-pkgs.nix { inherit pkgs; };
  sprPkgs = lib.optionals (spr != null) [ spr.packages.${pkgs.stdenv.hostPlatform.system}.default ];
  pkgsToInstall =
    (if pkgs.stdenv.isLinux then personalPkgs ++ commonPkgs else workPkgs ++ commonPkgs) ++ sprPkgs;
in
{
  imports = [
    ./git.nix
    ./fish.nix
  ];
  home.stateVersion = "23.05";

  home.activation.mise-install = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    ${pkgs.mise}/bin/mise prune
    ${pkgs.mise}/bin/mise install
  '';

  home.activation.nvim-lazy-sync = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    PATH="${lib.makeBinPath [ pkgs.git ]}:$PATH" \
      $DRY_RUN_CMD ${config.programs.neovim.finalPackage}/bin/nvim --headless "+Lazy! sync" +qa \
      || echo "Warning: Failed to sync Neovim plugins"
  '';

  # Let Home Manager install and manage itself.
  programs.home-manager.enable = true;

  programs.gh = {
    enable = true;
    settings = {
      git_protocol = "ssh";
    };
  };

  programs.mise = {
    enable = true;
    enableFishIntegration = true;
    globalConfig = {
      tools = {
        node = "lts";
        go = "1.25.3";
        java = [
          "temurin-25.0.1+8.0.LTS"
        ];
        gradle = "9.8.1";
      };
    };
  };

  programs.neovim = {
    enable = true;
    extraPackages = with pkgs; [
      tree-sitter
    ];
  };

  xdg.configFile = {
    nvim = {
      source = ./config/neovim/starter;
      recursive = true;
    };
    "bash/env.sh" = lib.mkIf pkgs.stdenv.isLinux {
      text = ''
        case ":$PATH:" in
          *":$HOME/.nix-profile/bin:"*) ;;
          *) export PATH="$HOME/.nix-profile/bin:/nix/var/nix/profiles/default/bin:$PATH" ;;
        esac
      '';
    };
    "environment.d/20-nix-path.conf" = lib.mkIf pkgs.stdenv.isLinux {
      text = ''
        PATH=${config.home.homeDirectory}/.nix-profile/bin:/nix/var/nix/profiles/default/bin:$PATH
        BASH_ENV=${config.home.homeDirectory}/.config/bash/env.sh
      '';
    };
  };

  home.sessionPath = [
    "$HOME/.nix-profile/bin"
  ];

  programs.fzf = {
    enable = true;
  };

  home.packages = pkgsToInstall;

  nix = {
    package = pkgs.nix;
    settings.experimental-features = [
      "nix-command"
      "flakes"
    ];
  };

  home.file = pkgs.lib.mkIf pkgs.stdenv.isDarwin {
    "Library/Rime/default.custom.yaml".source = ./files/rime/default.custom.yaml;
    "Library/Rime/squirrel.custom.yaml".source = ./files/rime/squirrel.custom.yaml;
  };
}
