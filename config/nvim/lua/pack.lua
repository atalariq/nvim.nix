-- Plugins, only where Neovim has no equivalent.
--
-- vim.pack is the package manager: plugins live under stdpath("data")/site,
-- never in this checkout. The committed nvim-pack-lock.json pins the revision
-- of every installed plugin; :VimPackUpdate shows pending updates.
--
-- The one entry is nvim-treesitter: the editor ships parsers for lua, vim,
-- markdown and c only, and the grammar set is a real gap. Parsers build with
-- the tree-sitter CLI or a C compiler, so a machine with neither keeps the
-- bundled parsers and skips the plugin.
local can_build = vim.fn.executable("tree-sitter") == 1 or vim.fn.executable("cc") == 1

-- Offline checks and first-run sandboxes set this to skip the clone.
if vim.env.NVIM_NO_PACK == "1" then
  can_build = false
end

if can_build and #vim.api.nvim_get_runtime_file("lua/nvim-treesitter/configs.lua", true) == 0 then
  vim.pack.add({
    { src = "https://github.com/nvim-treesitter/nvim-treesitter", version = "master" },
  })
end

if #vim.api.nvim_get_runtime_file("lua/nvim-treesitter/configs.lua", true) > 0 then
  require("nvim-treesitter.configs").setup({
    ensure_installed = {
      "bash",
      "c",
      "cpp",
      "css",
      "fish",
      "go",
      "html",
      "javascript",
      "json",
      "lua",
      "markdown",
      "markdown_inline",
      "nix",
      "python",
      "rust",
      "toml",
      "typescript",
      "typst",
      "yaml",
    },
    auto_install = false,
    highlight = { enable = true },
    indent = { enable = true },
  })
end

-- Bundled parsers work without any plugin; start them per buffer.
vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("dotfiles_treesitter", { clear = true }),
  callback = function(ev)
    pcall(vim.treesitter.start, ev.buf)
  end,
})
