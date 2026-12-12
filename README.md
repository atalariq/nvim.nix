# nvim.fn

Two profiles, one repository.

- **nvf (Nix hosts).** `modules/` builds the full editor: language servers,
  formatters, linters, completion, and Git UI. Its native runtime data lives
  in `config/nvim-fn/`.
- **Portable minimal (any machine).** `config/nvim/` is a small Lua profile
  built from Neovim's own features: native LSP, native completion, bundled
  treesitter parsers, built-in find/grep/terminal, and `vim.pack` for the one
  plugin that fills a real gap. No Nix, no plugin-manager framework.

## Prerequisites

- Portable profile: Neovim 0.12 or newer, plus `bash` and `git` for the
  installer. No Nix, Python, or Node.
- Nix profile: Nix with flakes; `nix develop` (or direnv) supplies `just` and
  `nixfmt`.

## Nix

```nix
{
  inputs.nvim-fn.url = "github:atalariq/nvim.fn";
  inputs.nvim-fn.inputs.nixpkgs.follows = "nixpkgs";
}
```

The flake exports the editor as a package; it does not export a Home Manager
module.

```sh
nix run github:atalariq/nvim.fn#neovim -- --version
nix run github:atalariq/nvim.fn#neovim-full
```

| Output | Contents |
|---|---|
| `neovim` | the kernel without language toolchains |
| `neovim-full` | the kernel plus LSP servers, formatters and linters |

The kernel lives in `modules/nvf.nix`. The full package also imports
`modules/langs.nix`; there is no host-selectable language stack.

## Portable minimal

Requires Neovim 0.12 or newer.

```sh
git clone https://github.com/atalariq/nvim.fn ~/nvim.fn
cd ~/nvim.fn
./scripts/link.sh --dry-run
./scripts/link.sh
```

That links `config/nvim` to `~/.config/nvim`. Only tracked config is linked;
plugins install into `stdpath("data")` and never into the checkout.

What the profile uses without plugins:

- `vim.lsp` with inline server definitions; a server starts only when its
  binary is on `PATH`.
- `vim.lsp.completion` for insert-mode completion.
- Bundled treesitter parsers for lua, vim, markdown, c and query.
- `:find`, `:grep`, `:vimgrep`, `:copen`, `:terminal`, `:mksession`.
- Native diagnostics, inlay hints, folding and spell checking.

One plugin is installed through `vim.pack`, with its revision pinned in
`nvim-pack-lock.json`:

| Plugin | Why it is not built in |
|---|---|
| `nvim-treesitter` | Neovim bundles a few parsers; the rest need a grammar source |

Grammar builds need the `tree-sitter` CLI or a C compiler. Without either, the
plugin is skipped and the bundled parsers still work. Built-in colorschemes are
used (`habamax`), so there is no theme dependency.

```vim
:VimPackUpdate     " review plugin updates
```

## Layout

```text
modules/              nvf kernel, options, commands, and mappings
config/nvim-fn/       nvf runtime: after/ftplugin, queries, snippets
config/nvim/          portable minimal profile
config/nvim/nvim-pack-lock.json
link-manifest.tsv     source -> $HOME map
scripts/link.sh       symlink installer with dry-run and undo
```

## Commands

```sh
just link          # link the portable profile into $HOME
just unlink        # remove only that link
just test          # installer contract tests
just check         # flake check and link tests
just build         # build the nvf editor
```

## License

MIT.
