{
  description = "Shared nvf-based Neovim configuration";

  nixConfig = {
    extra-substituters = [
      "https://cache.nixos.org"
      # CI builds the editor closure here, so a fresh host does not rebuild it.
      "https://atalariq.cachix.org"
      "https://nix-community.cachix.org"
      "https://nvf.cachix.org"
      "https://cache.numtide.com"
    ];
    extra-trusted-public-keys = [
      "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
      # Public key of https://cachix.org/api/v1/cache/atalariq.
      "atalariq.cachix.org-1:z3iXkfCPQAAy/qNwGVF7YEtQ2leRb3wyCLJ4HT6qJGE="
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      # nvf publishes the framework closure; the plugins in this repo still build.
      "nvf.cachix.org-1:GMQWiUhZ6ux9D5CvFFMwnc2nFrUHTeGaXRlVBXo+naI="
      "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
    ];
  };

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    nvf = {
      url = "github:NotAShelf/nvf";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      nvf,
    }:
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

      formatter = forAllSystems (system: (pkgsFor system).nixfmt);

      devShells = forAllSystems (
        system:
        let
          pkgs = pkgsFor system;
        in
        {
          default = pkgs.mkShell {
            packages = with pkgs; [
              just
              nixd
              nixfmt
            ];
          };
        }
      );

      checks = forAllSystems (
        system:
        let
          pkgs = pkgsFor system;
        in
        {
          # nvf builds the editor used on Nix hosts.
          editor = self.packages.${system}.neovim-full;

          # The portable profile must start headless with no plugins and no
          # network: core options, keymaps, native LSP wiring and autocmds.
          portable =
            pkgs.runCommand "nvim-portable-check"
              {
                nativeBuildInputs = [
                  pkgs.git
                  pkgs.neovim
                ];
              }
              ''
                export HOME=$TMPDIR/home
                export XDG_CONFIG_HOME=$HOME/.config
                export XDG_DATA_HOME=$HOME/.local/share
                export XDG_STATE_HOME=$HOME/.local/state
                mkdir -p "$HOME"
                NVIM_NO_PACK=1 nvim --headless                   -u ${./config/nvim}/init.lua                   --cmd "set runtimepath^=${./config/nvim}"                   '+lua assert(vim.o.shiftwidth == 2); assert(vim.o.number); assert(vim.g.mapleader == " ")'                   '+qa' 2>error.log || {
                    cat error.log >&2
                    exit 1
                  }
                touch $out
              '';

          link = pkgs.runCommand "link-tests" { nativeBuildInputs = [ pkgs.bash ]; } ''
            cd ${self}
            export HOME=$TMPDIR/home
            mkdir -p "$HOME"
            bash tests/test_link.sh
            touch $out
          '';
        }
      );
    };
}
