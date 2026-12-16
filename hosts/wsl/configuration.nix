{ pkgs, ... }:

{
  wsl.enable = true;
  wsl.defaultUser = "nixos";
  wsl.interop = {
    register = true;
    includePath = true;
  };

  networking.hostName = "nixos-wsl";

  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];

  nix.settings.auto-optimise-store = true;

  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };

  nixpkgs.config.allowUnfree = true;

  environment.systemPackages = with pkgs; [
    git
    curl
    wget
    vim
  ];

  programs.ssh = {
    startAgent = true;
    extraConfig = ''
      Host github.com
        AddKeysToAgent yes
      Host *
    '';
  };

  programs.zsh.enable = true;
  programs.nix-ld.enable = true;

  virtualisation.docker.enable = true;
  users.users.nixos.extraGroups = [ "docker" ];
  users.users.nixos.shell = pkgs.zsh;

  system.stateVersion = "26.11";

  sops = {
    defaultSopsFile = ../../secrets/secrets.yaml;
    defaultSopsFormat = "yaml";

    age = {
      keyFile = "/home/nixos/.config/sops/age/keys.txt";
      sshKeyPaths = [];
    };

    secrets = {
      example_secret = {
        owner = "nixos";
        mode = "0400";
      };
    };
  };
}
