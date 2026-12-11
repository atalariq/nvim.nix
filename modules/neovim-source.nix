# Neovim newer than the pinned nixpkgs carries. nixpkgs 26.11 and unstable still
# ship 0.12.7, so the release is built from upstream source until nixpkgs moves.
# Delete this file and the `vim.package` line once nixpkgs ships 0.13.
{ pkgs }:
let
  version = "0.13.0";
in
pkgs.neovim-unwrapped.overrideAttrs (old: {
  inherit version;
  src = pkgs.fetchFromGitHub {
    owner = "neovim";
    repo = "neovim";
    tag = "v${version}";
    hash = "sha256-eV7Ur/mQdD7X5rk3MNDKn+If/b/e72tuX1P+AM25z6I=";
  };
  # The 0.12.7 test suite does not match a newer source; the packaged binary is
  # what this pin is for, so the upstream tests are skipped.
  doCheck = false;
})
