{
  description = "Shared nvf-based Neovim configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    nvf = {
      url = "github:NotAShelf/nvf";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { self, nixpkgs, nvf }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
      pkgsFor =
        system:
        import nixpkgs {
          inherit system;
          config.allowUnfree = true;
        };
      mkEditor =
        system: args:
        import ./modules/package.nix (
          {
            inherit nvf;
            pkgs = pkgsFor system;
          }
          // args
        );
    in
    {
      packages = forAllSystems (system: {
        default = mkEditor system { };
        neovim = mkEditor system { };
        neovim-full = mkEditor system {
          profile = "full";
          nerdFont = true;
        };
      });

      homeManagerModules.default = import ./modules/hm.nix { inherit nvf; };

      formatter = forAllSystems (system: (pkgsFor system).nixfmt);
    };
}
