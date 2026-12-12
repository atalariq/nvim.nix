{
  nvf,
  pkgs,
  # The store copy of the runtime tree is the default. A private host can pass
  # a live path so after/ftplugin, queries and snippets stay editable.
  runtime ? ../config/nvim-fn,
  nerdFont ? false,
  profile ? "minimal",
}:
let
  inherit (pkgs) lib;
  nvfPlugins = import ./plugins.nix { inherit pkgs profile; };
in
(nvf.lib.neovimConfiguration {
  inherit pkgs;
  modules = [
    (import ./nvf.nix { inherit runtime nerdFont profile; })
    nvfPlugins.module
    (import ./runtime-layer.nix { inherit runtime; })
  ]
  ++ lib.optional (profile == "full") ./langs.nix;
}).neovim
