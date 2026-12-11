-- Editor-wide options. Built-in defaults are kept where they are already good.
local opt = vim.opt

vim.loader.enable()

-- Search and completion.
opt.ignorecase = true
opt.smartcase = true
opt.completeopt = "menu,menuone,noselect"
opt.pumheight = 10

-- Lines and numbers.
opt.number = true
opt.relativenumber = true
opt.cursorline = true
opt.signcolumn = "yes"
opt.wrap = false
opt.linebreak = true
opt.breakindent = true
opt.list = true
opt.listchars = { tab = "» ", trail = "·", nbsp = "␣" }
opt.smoothscroll = true
opt.scrolloff = 8
opt.sidescrolloff = 8

-- Indentation.
opt.tabstop = 2
opt.shiftwidth = 2
opt.expandtab = true
opt.smartindent = true

-- Splits and windows.
opt.splitbelow = true
opt.splitright = true
opt.winborder = "rounded"

-- Editing.
opt.clipboard = "unnamedplus"
opt.mouse = "a"
opt.undofile = true
opt.showmode = false
opt.inccommand = "split"

-- Folds from treesitter.
opt.foldmethod = "expr"
opt.foldexpr = "v:lua.vim.treesitter.foldexpr()"
opt.foldlevel = 99
opt.foldlevelstart = 99
opt.foldtext = ""

-- Sessions keep the shape of the workspace, not the whole editor state.
opt.sessionoptions = "buffers,curdir,folds,tabpages,winsize"

-- Timing.
opt.updatetime = 250
opt.timeoutlen = 300

-- Spelling for prose filetypes is enabled in autocmds.
opt.spelllang = { "en_us", "id" }

-- Diagnostics. No plugin: the built-in UI is enough.
vim.diagnostic.config({
  virtual_text = true,
  update_in_insert = false,
  signs = {
    text = {
      [vim.diagnostic.severity.ERROR] = vim.g.have_nerd_font and "󰅚 " or "E ",
      [vim.diagnostic.severity.WARN] = vim.g.have_nerd_font and "󰀪 " or "W ",
      [vim.diagnostic.severity.INFO] = vim.g.have_nerd_font and "󰋽 " or "I ",
      [vim.diagnostic.severity.HINT] = vim.g.have_nerd_font and "󰌵 " or "H ",
    },
  },
})

-- Spell files are user data, not repository files.
vim.fn.mkdir(vim.fn.stdpath("data") .. "/spell", "p")
opt.spellfile = vim.fn.stdpath("data") .. "/spell/en.utf-8.add"

-- A readable dark default; colorschemes are built in.
vim.opt.background = "dark"
pcall(vim.cmd.colorscheme, "habamax")
