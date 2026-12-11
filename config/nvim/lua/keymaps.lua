-- Keymaps built from editor features only. Plugin-free by design: a map that
-- needs a plugin belongs in the nvf profile under modules/, not here.
local map = vim.keymap.set

-- Insert mode: leave with jk/kj, save with ctrl+s.
map("i", "jk", "<Esc>", { desc = "Normal mode" })
map("i", "kj", "<Esc>", { desc = "Normal mode" })
map("i", "<C-s>", "<Esc><cmd>update<cr>", { desc = "Save" })

-- Files and search. :find, :vimgrep and :grep are built in; these wrappers
-- only add a prompt.
local function prompt(cmd)
  vim.ui.input({ prompt = cmd .. ": " }, function(input)
    if input and input ~= "" then
      vim.cmd(cmd .. " " .. input)
    end
  end)
end

map("n", "<leader>ff", function()
  prompt("find")
end, { desc = "Find file" })
map("n", "<leader>fg", function()
  vim.ui.input({ prompt = "grep: " }, function(input)
    if input and input ~= "" then
      vim.cmd("silent grep! " .. input)
      vim.cmd.copen()
    end
  end)
end, { desc = "Grep and open quickfix" })
map("n", "<leader>fb", "<cmd>buffers<cr>", { desc = "Buffers" })
map("n", "<leader>fh", "<cmd>help<cr>", { desc = "Help" })
map("n", "<leader>fk", "<cmd>map<cr>", { desc = "Keymaps" })
map("n", "<leader>fo", "<cmd>oldfiles<cr>", { desc = "Old files" })
map("n", "<leader>fq", "<cmd>copen<cr>", { desc = "Quickfix" })
map("n", "<leader>fd", function()
  vim.diagnostic.setloclist()
end, { desc = "Document diagnostics" })
map("n", "<leader>fD", function()
  vim.diagnostic.setqflist()
end, { desc = "Workspace diagnostics" })

-- Files and buffers.
map("n", "<leader>e", "<cmd>edit .<cr>", { desc = "File explorer" })
map("n", "<leader>bn", "<cmd>enew<cr>", { desc = "New buffer" })
map("n", "<leader>bv", "<cmd>vsplit<cr>", { desc = "Vertical split" })
map("n", "<leader>w", "<cmd>write<cr>", { desc = "Save" })
map("n", "<leader>q", "<cmd>quit<cr>", { desc = "Quit" })
map("n", "<leader>bd", "<cmd>bdelete<cr>", { desc = "Close buffer" })

-- Movement and editing.
map({ "n", "x" }, "j", "v:count == 0 ? 'gj' : 'j'", { expr = true, desc = "Down" })
map({ "n", "x" }, "k", "v:count == 0 ? 'gk' : 'k'", { expr = true, desc = "Up" })
map("n", "<C-h>", "<C-w>h", { desc = "Window left" })
map("n", "<C-j>", "<C-w>j", { desc = "Window down" })
map("n", "<C-k>", "<C-w>k", { desc = "Window up" })
map("n", "<C-l>", "<C-w>l", { desc = "Window right" })
map("n", "<C-u>", "<C-u>zz", { desc = "Half-page up, centered" })
map("n", "<C-d>", "<C-d>zz", { desc = "Half-page down, centered" })
map("n", "n", "nzzzv", { desc = "Next search, centered" })
map("n", "N", "Nzzzv", { desc = "Previous search, centered" })
map("n", "Y", "y$", { desc = "Yank to end of line" })
map("n", "J", "mzJ`z", { desc = "Join keeping cursor" })
map("n", "<Tab>", "<cmd>bnext<cr>", { desc = "Next buffer" })
map("n", "<S-Tab>", "<cmd>bprevious<cr>", { desc = "Previous buffer" })
map("n", "<C-s>", "<cmd>update<cr>", { desc = "Save" })
map("n", "<leader>uw", function()
  vim.wo.wrap = not vim.wo.wrap
end, { desc = "Toggle wrap" })
map("n", "<leader>ul", function()
  local lines = vim.diagnostic.config().virtual_lines
  vim.diagnostic.config({ virtual_lines = not lines, virtual_text = lines })
end, { desc = "Toggle diagnostic virtual lines" })
map("n", "<leader>cd", function()
  local root = vim.fs.root(0, { ".git", "package.json", "Cargo.toml", "go.mod", "pyproject.toml" })
  vim.cmd.cd(root or vim.fn.expand("%:p:h"))
end, { desc = "Cd to project root" })

-- Visual mode: keep the selection while indenting.
map("x", "<", "<gv", { desc = "Indent left" })
map("x", ">", ">gv", { desc = "Indent right" })

-- Terminal and sessions.
map("n", "<leader>tt", "<cmd>terminal<cr>", { desc = "Terminal" })
map("n", "<leader>ss", function()
  local file = vim.fn.stdpath("state") .. "/session.vim"
  vim.cmd("mksession! " .. vim.fn.fnameescape(file))
  vim.notify("Session saved to " .. file)
end, { desc = "Save session" })
map("n", "<leader>sl", function()
  local file = vim.fn.stdpath("state") .. "/session.vim"
  if vim.fn.filereadable(file) == 1 then
    vim.cmd("source " .. vim.fn.fnameescape(file))
    vim.notify("Session loaded")
  else
    vim.notify("No saved session yet", vim.log.levels.WARN)
  end
end, { desc = "Load session" })

-- Quickfix navigation without a plugin.
map("n", "]q", "<cmd>cnext<cr>", { desc = "Next quickfix item" })
map("n", "[q", "<cmd>cprevious<cr>", { desc = "Previous quickfix item" })

-- Native format-on-save is not part of Neovim; the full editor owns that.
-- The portable profile keeps formatting manual: :%!nixfmt, gq, or an external
-- formatter through the terminal.
