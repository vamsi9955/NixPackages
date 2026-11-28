{
  description = "My Custom Packages and Modules";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    ## Other flakes
    solidcraft.url = "github:tangency-labs/solidcraft";
    linux-wallpaper-engine.url = "github:jagrat7/linux-wallpaper-engine";
    psysonic.url = "github:Psysonic/psysonic";
    matugen.url = "github:/InioX/Matugen";
    quickshell = {
      url = "git+https://git.outfoxxed.me/outfoxxed/quickshell";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, solidcraft, matugen, linux-wallpaper-engine, quickshell, psysonic, ... }@inputs:
    let
      systems = [ "x86_64-linux" "aarch64-linux" ];
      forEachSystem = nixpkgs.lib.genAttrs systems;
    in {
      # 1. EXPORT OVERLAY
      # overlays.default = import ./pkgs/default.nix;
      overlays.default = final: prev:
        (import ./pkgs/default.nix final prev) // {
          solidcraft = solidcraft.packages.${prev.stdenv.hostPlatform.system}.solidcraft;
          linux-wallpaper-engine = linux-wallpaper-engine.packages.${prev.stdenv.hostPlatform.system}.default;
          matugen = matugen.packages.${prev.stdenv.hostPlatform.system}.default;
          quickshell = quickshell.packages.${prev.stdenv.hostPlatform.system}.default;
          psysonic = psysonic.packages.${pkgs.stdenv.hostPlatform.system}.psysonic;
        };
      # 2. EXPORT ALL PACKAGES ACTUALLY IN THIS REPO
      packages = forEachSystem (system:
        let
          pkgs = import nixpkgs {
            inherit system;
            config.allowUnfree = true;
          };
        in {
          grimmory = pkgs.callPackage ./pkgs/grimmory/package.nix { };
          bytestash = pkgs.callPackage ./pkgs/bytestash/package.nix { };
          # bookorbit = pkgs.callPackage ./pkgs/bookorbit/package.nix { };
          decky-loader = pkgs.callPackage ./pkgs/decky-loader/default.nix { };
          bibata-hyprcursor = pkgs.callPackage ./pkgs/bibata-hyprcursor/default.nix { };
          it-tools = pkgs.callPackage ./pkgs/it-tools/package.nix { };
          networking-toolbox = pkgs.callPackage ./pkgs/networking-toolbox/package.nix { };
          omni-tools = pkgs.callPackage ./pkgs/omni-tools/package.nix { };
          mazanoke = pkgs.callPackage ./pkgs/mazanoke/package.nix { };
          yamtrack = pkgs.callPackage ./pkgs/yamtrack/default.nix { };
          yamtrack-git = pkgs.callPackage ./pkgs/yamtrack/yamtrack-git.nix { };
          ab-download-manager = pkgs.callPackage ./pkgs/ab-download-manager/package.nix { };
          komf = pkgs.callPackage ./pkgs/komf/package.nix { };

          solidcraft = solidcraft.packages.${system}.solidcraft;
          linux-wallpaper-engine = linux-wallpaper-engine.packages.${system}.default;
          psysonic = psysonic.packages.${system}.psysonic;
          matugen = matugen.packages.${system}.default;
          quickshell = quickshell.packages.${system}.default;
        }
      );

      # 3. EXPORT MODULES (Mapped to actual repo paths)
      nixosModules = {
        default = self.nixosModules.all;
        all = { ... }: {
          imports = [
            # ./pkgs/grimmory/module.nix
            ./pkgs/bytestash/module.nix
            # ./pkgs/bookorbit/module.nix
            ./pkgs/it-tools/module.nix
          ];
        };
        grimmory = import ./pkgs/grimmory/module.nix;
        bytestash = import ./pkgs/bytestash/module.nix;
        bookorbit = import ./pkgs/bookorbit/module.nix;
        it-tools = import ./pkgs/it-tools/module.nix;
      };
    };
}
