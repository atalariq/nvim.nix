# nvim.nix

Shared Neovim configuration built on [nvf](https://github.com/NotAShelf/nvf).
The Home Manager module and the standalone package use the same kernel, so the
editor you install and the editor you run cannot drift.

## Use it

```nix
{
  inputs.nvim-nix.url = "github:atalariq/nvim.nix";

  # in a Home Manager module
  imports = [ inputs.nvim-nix.homeManagerModules.default ];
  nvimNix = {
    enable = true;
    profile = "full";
    theme = "everforest";
    stacks = [ "nix" "python" "go" ];
  };
}
```

Standalone:

```sh
nix run github:atalariq/nvim.nix#neovim -- --version
nix run github:atalariq/nvim.nix#neovim-full
```

## Options

| Option | Default | Meaning |
|---|---|---|
| `nvimNix.enable` | `false` | Install and configure the editor |
| `nvimNix.profile` | `"minimal"` | `minimal` or `full` (language servers and formatters) |
| `nvimNix.nerdFont` | `false` | Use Nerd Font glyphs |
| `nvimNix.runtime` | `null` | Override the runtime tree, for example a live checkout |
| `nvimNix.theme` | `"everforest"` | `gruvbox`, `everforest` or `flexoki` |
| `nvimNix.palette` | `null` | Base16 override, for example from Stylix |
| `nvimNix.stacks` | `[]` | Language stacks for the full profile |

The module keeps nvf's `programs.nvf` namespace, so another module can still add
plugins through `programs.nvf.settings.vim.startPlugins`.

## Binary cache

The pinned nvf and nixpkgs revisions substitute from `cache.nixos.org` and
`nix-community.cachix.org`; add both as trusted substituters if your host does
not already use them.

## Layout

- `modules/nvf.nix` — behaviour: options, maps, autocmds, plugins
- `modules/langs.nix` — language modules gated by `nvimNix.stacks`
- `modules/plugins.nix` — plugins not packaged by nixpkgs or nvf
- `modules/runtime-layer.nix` — the runtime tree on the runtimepath
- `modules/runtime/` — after/ftplugin overrides, queries, snippets
- `modules/package.nix`, `modules/hm.nix` — package and Home Manager entrypoints

## License

MIT.
