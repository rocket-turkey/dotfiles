{
  description = "Declarative Windows and NixOS workstation";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    nixos-wsl = {
      url = "github:nix-community/NixOS-WSL";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    authentik-nix.url = "github:nix-community/authentik-nix";

    wazuh-nix = {
      url = "github:ruiiiijiiiiang/wazuh-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    wazuh-docker = {
      url = "github:wazuh/wazuh-docker/v4.14.11";
      flake = false;
    };
  };

  outputs = { nixpkgs, nixos-wsl, home-manager, sops-nix, authentik-nix, wazuh-nix, wazuh-docker, ... }:
    let
      wslModules = [
        nixos-wsl.nixosModules.default
        ./hosts/wsl/configuration.nix

        home-manager.nixosModules.home-manager
        {
          home-manager.useGlobalPkgs = true;
          home-manager.useUserPackages = true;
          home-manager.users.nixos = import ./home/default.nix;
        }

        sops-nix.nixosModules.sops
        authentik-nix.nixosModules.default
        ./hosts/wsl/identity.nix
      ];
      mkWsl = modules: nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        modules = wslModules ++ modules;
      };
    in
    {
      nixosConfigurations.wsl = mkWsl [ ];
      nixosConfigurations.wsl-wazuh = mkWsl [
        wazuh-nix.nixosModules.default
        (import ./hosts/wsl/wazuh.nix { inherit wazuh-docker; })
      ];
    };
}
