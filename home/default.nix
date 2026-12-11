{ pkgs, ... }:

{
  home.username = "nixos";
  home.homeDirectory = "/home/nixos";

  home.stateVersion = "26.11";

  home.packages = with pkgs; [
    ripgrep
    fd
    bat
    jq
    yq-go
    btop
    fzf
    lazygit
    gh
    fastfetch
    just
    uv
    gitleaks
    sops
    age
    ssh-to-age
    pre-commit
  ];

  programs.home-manager.enable = true;

  programs.git = {
    enable = true;

    settings = {
      user = {
        name = "Dallas Gaddis";
        email = "dgaddis@mymcpl.org";
      };

      init.defaultBranch = "main";
      pull.rebase = true;
      push.autoSetupRemote = true;
      core.editor = "nvim";
      fetch.prune = true;
    };
  };

  programs.zsh = {
    enable = true;
    enableCompletion = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;

    shellAliases = {
      cat = "bat";
      rebuild = "sudo nixos-rebuild switch --flake ~/dotfiles#wsl";
    };
  };

  programs.starship.enable = true;
  programs.zoxide.enable = true;
  programs.fzf.enable = true;
  programs.neovim.enable = true;

  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };

  programs.eza = {
    enable = true;
    enableZshIntegration = true;
    icons = "auto";
    git = true;
    extraOptions = [
      "--group-directories-first"
      "--header"
    ];
  };
}
