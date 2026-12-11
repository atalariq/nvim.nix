-- Minimal portable Neovim profile.
--
-- This is the editor for a machine without Nix. It deliberately uses Neovim's
-- own features first: native LSP, native completion, bundled treesitter
-- parsers, built-in :find/:grep/:terminal, and vim.pack for the one plugin that
-- adds grammar coverage. The full Nix editor is nvf in modules/; the two are
-- separate profiles on purpose.
--
-- Requires Neovim 0.12 or newer (vim.pack, vim.lsp.completion).

vim.g.mapleader = " "
vim.g.maplocalleader = "\\"
vim.g.have_nerd_font = vim.env.NVIM_NERD_FONT ~= "0"

require("options")
require("keymaps")
require("pack")
require("lsp")
