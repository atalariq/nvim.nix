# Standalone Neovim built from the same kernel the Home Manager module uses.
# The public output and the installed editor therefore cannot drift.
{
  nvf,
  pkgs,
  # The store copy of the runtime tree is the default. A private host can pass
  # a live path so after/ftplugin, queries and snippets stay editable.
  runtime ? ./runtime,
  nerdFont ? false,
  profile ? "minimal",
  stacks ? [
    "node"
    "bun"
    "python"
    "go"
    "rust"
    "cc"
    "php"
    "vue"
    "sql"
  ],
}:
let
  inherit (pkgs) lib;
  nvfPlugins = import ./plugins.nix { inherit pkgs profile; };
  langs = lib.optionals (profile == "full") [
    (import ./langs.nix { inherit stacks; })
  ];
in
(nvf.lib.neovimConfiguration {
  inherit pkgs;
  modules = [
    (import ./nvf.nix { inherit runtime nerdFont profile; })
    nvfPlugins.module
    (import ./runtime-layer.nix { inherit runtime; })
  ]
  ++ langs;
}).neovim
