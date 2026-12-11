-- Editor-wide autocommands. Filetype maps and settings stay in after/ftplugin.
local group = vim.api.nvim_create_autocmd
local augroup = vim.api.nvim_create_augroup("dotfiles", { clear = true })
local lsp_group = vim.api.nvim_create_augroup("dotfiles_lsp", { clear = true })

-- Trim trailing whitespace on code buffers, keeping the cursor in place.
group("BufWritePre", {
  group = augroup,
  desc = "Trim trailing whitespace",
  callback = function()
    local ft = vim.bo.filetype
    if ft == "markdown" or ft == "typst" or ft == "text" then
      return
    end
    local save = vim.fn.getpos(".")
    vim.cmd([[%s/\s\+$//e]])
    vim.fn.setpos(".", save)
  end,
})

-- Reload files that changed on disk when the terminal regains focus.
group({ "FocusGained", "TermClose", "TermLeave" }, {
  group = augroup,
  desc = "Reload files changed on disk",
  callback = function()
    if vim.o.buftype ~= "nofile" then
      vim.cmd("checktime")
    end
  end,
})

group("VimResized", {
  group = augroup,
  desc = "Equalize splits after a resize",
  callback = function()
    local tab = vim.fn.tabpagenr()
    vim.cmd("tabdo wincmd =")
    vim.cmd("tabnext " .. tab)
  end,
})

group("BufReadPost", {
  group = augroup,
  desc = "Restore the last cursor position",
  callback = function(ev)
    if vim.tbl_contains({ "gitcommit" }, vim.bo[ev.buf].filetype) then
      return
    end
    local mark = vim.api.nvim_buf_get_mark(ev.buf, '"')
    local count = vim.api.nvim_buf_line_count(ev.buf)
    if mark[1] > 0 and mark[1] <= count then
      pcall(vim.api.nvim_win_set_cursor, 0, mark)
    end
  end,
})

group("FileType", {
  group = augroup,
  pattern = {
    "PlenaryTestPopup",
    "checkhealth",
    "dbout",
    "gitsigns-blame",
    "grug-far",
    "help",
    "lspinfo",
    "notify",
    "qf",
    "startuptime",
    "tsplayground",
  },
  desc = "Close transient buffers with q",
  callback = function(ev)
    vim.bo[ev.buf].buflisted = false
    vim.schedule(function()
      vim.keymap.set("n", "q", function()
        vim.cmd("close")
        pcall(vim.api.nvim_buf_delete, ev.buf, { force = true })
      end, { buffer = ev.buf, silent = true, desc = "Quit buffer" })
    end)
  end,
})

group("BufWritePre", {
  group = augroup,
  desc = "Create missing parent directories",
  callback = function(ev)
    if ev.match:match("^%w%w+:[\\/][\\/]") then
      return
    end
    local file = vim.uv.fs_realpath(ev.match) or ev.match
    vim.fn.mkdir(vim.fn.fnamemodify(file, ":p:h"), "p")
  end,
})

group("FileType", {
  group = augroup,
  pattern = "man",
  desc = "Keep man buffers unlisted",
  callback = function(ev)
    vim.bo[ev.buf].buflisted = false
  end,
})

group("FileType", {
  group = augroup,
  pattern = { "json", "jsonc", "json5" },
  desc = "Do not conceal JSON",
  callback = function()
    vim.opt_local.conceallevel = 0
  end,
})

group("FileType", {
  group = augroup,
  pattern = { "text", "plaintex", "typst", "gitcommit", "markdown" },
  desc = "Spell checking for prose",
  callback = function()
    vim.opt_local.spell = true
    vim.opt_local.spelllang = { "id", "en" }
  end,
})

group("FileType", {
  group = augroup,
  desc = "Do not continue comments on o/O",
  callback = function()
    vim.bo.formatoptions = vim.bo.formatoptions:gsub("[cr]", "")
  end,
})

group("TextYankPost", {
  group = augroup,
  desc = "Highlight the yanked region",
  callback = function()
    vim.highlight.on_yank({ timeout = 150 })
  end,
})

group("FileChangedShellPost", {
  group = augroup,
  desc = "Notify when a buffer was reloaded",
  callback = function()
    vim.notify("File changed on disk; buffer reloaded", vim.log.levels.WARN)
  end,
})

-- Inlay hints once per buffer; the toggle stays idempotent.
group("LspAttach", {
  group = lsp_group,
  desc = "Enable inlay hints once per buffer",
  callback = function(ev)
    local client = ev.data and vim.lsp.get_client_by_id(ev.data.client_id)
    if client and client:supports_method("textDocument/inlayHint") and vim.b[ev.buf].dotfiles_inlay == nil then
      vim.b[ev.buf].dotfiles_inlay = true
      vim.lsp.inlay_hint.enable(true, { bufnr = ev.buf })
    end
  end,
})
