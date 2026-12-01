{
  description = "munibot, the cutest bot for Discord and Twitch, personality included";

  inputs = {
    nixpkgs.url = "github:cachix/devenv-nixpkgs/rolling";

    crate2nix = {
      url = "github:nix-community/crate2nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    devenv = {
      url = "github:cachix/devenv";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    musicaloft-shell = {
      url = "github:musicaloft/musicaloft-shell";
      flake = false;
    };

    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];
      forAllSystems = inputs.nixpkgs.lib.genAttrs systems;

      devenvArgs = system: {
        inherit inputs;
        pkgs = inputs.nixpkgs.legacyPackages.${system};
        modules = [
          "${inputs.musicaloft-shell}/devenv.nix"
          ./devenv.nix
        ];
      };
    in
    {
      # the shell asserts that devenv can find the project root, so entering it
      # needs `nix develop --no-pure-eval`
      devShells = forAllSystems (system: {
        default = inputs.devenv.lib.mkShell (devenvArgs system);
      });

      # evaluated without forcing the shell, so packages still build in pure
      # evaluation (e.g. from a nixos configuration using the overlay)
      packages = forAllSystems (system: (inputs.devenv.lib.mkConfig (devenvArgs system)).outputs);

      overlays.default = final: prev: {
        munibot = inputs.self.packages.${prev.stdenv.hostPlatform.system}.default;
      };

      nixosModules.default = import ./nix/nixos.nix inputs.self;
    };
}
