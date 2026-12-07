{
  description = "NixOS Configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # A newer nixpkgs only for the waifu desktop's shell: Quickshell and the Qt
    # modules it loads (multimedia for sounds, shadertools for its shaders).
    nixpkgs-shell.url = "github:NixOS/nixpkgs/nixos-unstable";

    hyprland.url = "github:hyprwm/Hyprland";
    hypr-contrib = {
      url = "github:hyprwm/contrib";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    claude-code = {
      url = "github:sadjow/claude-code-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    yazi-plugins = {
      url = "github:yazi-rs/plugins";
      flake = false;
    };
  };

  outputs =
    { nixpkgs, ... }@inputs:
    let
      system = "x86_64-linux";

      # One configuration per folder in ./hosts that has a host.nix (made by
      # ./install.sh). The folder name is the machine's hostname, so
      # `nixos-rebuild --flake .` and `nh os` pick the right one by themselves.
      hostNames = builtins.attrNames (
        nixpkgs.lib.filterAttrs (
          name: type: type == "directory" && builtins.pathExists (./hosts + "/${name}/host.nix")
        ) (builtins.readDir ./hosts)
      );

      mkHost =
        hostname:
        let
          # What differs between machines: user, themes, GPU, boot partition.
          host = import (./hosts + "/${hostname}/host.nix");
          inherit (host) username;
          version = host.stateVersion;
          args = {
            inherit
              inputs
              username
              hostname
              version
              system
              host
              ;
          };
        in
        nixpkgs.lib.nixosSystem {
          specialArgs = args;
          modules = [
            (./hosts + "/${hostname}/configuration.nix")
            inputs.home-manager.nixosModules.home-manager
            {
              nixpkgs.hostPlatform = system;
              nixpkgs.config.allowUnfree = true;
              nixpkgs.overlays = [ inputs.claude-code.overlays.default ];

              home-manager = {
                useGlobalPkgs = true;
                useUserPackages = true;
                backupFileExtension = "backup";
                extraSpecialArgs = args;
                users.${username} = import ./modules/home;
              };
            }
          ];
        };
    in
    {
      nixosConfigurations = nixpkgs.lib.genAttrs hostNames mkHost;
    };
}
