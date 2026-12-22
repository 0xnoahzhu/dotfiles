-- =============================================================================
-- Core Autocommands, BigFile Guard, Treesitter & LSP On-Attach
-- =============================================================================

local function augroup(name)
  return vim.api.nvim_create_augroup("core_" .. name, { clear = true })
end

-- BigFile protection (> 1.5 MB or minified single-line files)
vim.api.nvim_create_autocmd("BufReadPre", {
  group = augroup("bigfile"),
  callback = function(ev)
    local ok, stats = pcall(vim.uv.fs_stat, vim.api.nvim_buf_get_name(ev.buf))
    if ok and stats and stats.size > 1.5 * 1024 * 1024 then
      vim.b[ev.buf].bigfile = true
      vim.bo[ev.buf].swapfile = false
      vim.bo[ev.buf].undolevels = -1
      vim.bo[ev.buf].syntax = "OFF"
      vim.wo.foldmethod = "manual"
    end
  end,
})

-- Auto-start native Treesitter highlighting when a parser is installed
vim.api.nvim_create_autocmd("FileType", {
  group = augroup("treesitter_start"),
  callback = function(ev)
    if vim.b[ev.buf].bigfile then
      return
    end
    pcall(vim.treesitter.start, ev.buf)
  end,
})

-- Reload external file modifications automatically
vim.api.nvim_create_autocmd({ "FocusGained", "BufEnter", "CursorHold", "TermClose", "TermLeave" }, {
  group = augroup("checktime"),
  callback = function()
    if vim.fn.mode() ~= "c" and vim.o.buftype == "" then
      vim.cmd("silent! checktime")
    end
  end,
})

-- Highlight on yank
vim.api.nvim_create_autocmd("TextYankPost", {
  group = augroup("highlight_yank"),
  callback = function()
    vim.hl.hl_op({ timeout = 150 })
  end,
})

-- Equalize splits when terminal window resizes
vim.api.nvim_create_autocmd("VimResized", {
  group = augroup("resize_splits"),
  callback = function()
    local cur_tab = vim.fn.tabpagenr()
    vim.cmd("tabdo wincmd =")
    vim.cmd("tabnext " .. cur_tab)
  end,
})

-- Restore last cursor position when opening a file
vim.api.nvim_create_autocmd("BufReadPost", {
  group = augroup("last_loc"),
  callback = function(ev)
    local exclude = { "gitcommit", "gitrebase" }
    if vim.tbl_contains(exclude, vim.bo[ev.buf].filetype) or vim.b[ev.buf].last_loc then
      return
    end
    vim.b[ev.buf].last_loc = true
    local mark = vim.api.nvim_buf_get_mark(ev.buf, '"')
    local lcount = vim.api.nvim_buf_line_count(ev.buf)
    if mark[1] > 0 and mark[1] <= lcount then
      pcall(vim.api.nvim_win_set_cursor, 0, mark)
    end
  end,
})

-- Close utility buffers quickly with `q`
vim.api.nvim_create_autocmd("FileType", {
  group = augroup("close_with_q"),
  pattern = { "checkhealth", "help", "lspinfo", "man", "qf", "query" },
  callback = function(ev)
    vim.bo[ev.buf].buflisted = false
    vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = ev.buf, silent = true, desc = "Close buffer" })
  end,
})

-- Soft-wrap & spellcheck in prose filetypes
vim.api.nvim_create_autocmd("FileType", {
  group = augroup("prose"),
  pattern = { "gitcommit", "markdown" },
  callback = function()
    vim.wo.wrap = true
    vim.wo.spell = false
  end,
})

-- Auto-create parent directories when saving a new file
vim.api.nvim_create_autocmd("BufWritePre", {
  group = augroup("auto_mkdir"),
  callback = function(ev)
    if ev.match:match("^%w%w+:[\\/][\\/]") then
      return
    end
    local file = vim.uv.fs_realpath(ev.match) or ev.match
    vim.fn.mkdir(vim.fn.fnamemodify(file, ":p:h"), "p")
  end,
})

-- Native LSP Diagnostics & Buffer Keymaps
vim.diagnostic.config({
  underline = true,
  update_in_insert = false,
  severity_sort = true,
  float = { border = "single", source = "if_many" },
  signs = {
    text = {
      [vim.diagnostic.severity.ERROR] = " ",
      [vim.diagnostic.severity.WARN] = " ",
      [vim.diagnostic.severity.HINT] = " ",
      [vim.diagnostic.severity.INFO] = " ",
    },
  },
  virtual_text = {
    spacing = 4,
    source = "if_many",
    prefix = "■",
  },
})

vim.api.nvim_create_autocmd("LspAttach", {
  group = augroup("lsp_attach"),
  callback = function(ev)
    local client = vim.lsp.get_client_by_id(ev.data.client_id)
    local buf = ev.buf
    if vim.b[buf].bigfile and client then
      client.server_capabilities.semanticTokensProvider = nil
    end

    local function bmap(mode, lhs, rhs, desc)
      vim.keymap.set(mode, lhs, rhs, { buffer = buf, silent = true, desc = desc })
    end

    local picker = require("core.picker")
    local hover = require("core.hover")
    bmap("n", "gd", function() picker.lsp_locations("textDocument/definition", "DEFINITIONS") end, "Goto Definition")
    bmap("n", "gr", function() picker.lsp_locations("textDocument/references", "REFERENCES") end, "References")
    bmap("n", "gI", function() picker.lsp_locations("textDocument/implementation", "IMPLEMENTATIONS") end, "Goto Implementation")
    bmap("n", "gy", function() picker.lsp_locations("textDocument/typeDefinition", "TYPE DEFINITIONS") end, "Goto Type Definition")
    bmap("n", "gt", function() picker.lsp_locations("textDocument/typeDefinition", "TYPE DEFINITIONS") end, "Goto Type Definition")

    bmap("n", "gD", vim.lsp.buf.declaration, "Goto Declaration")
    bmap("n", "K", hover.hover, "Hover Documentation")
    bmap("n", "gK", hover.signature, "Signature Help")
    bmap({ "n", "x" }, "<leader>ca", vim.lsp.buf.code_action, "Code Action")
    bmap({ "n", "x" }, "<leader>la", vim.lsp.buf.code_action, "Code Action")
    bmap("n", "<leader>cr", vim.lsp.buf.rename, "Rename Symbol")
    bmap("n", "<leader>ll", vim.lsp.codelens.run, "Run CodeLens")
    bmap("n", "<leader>lr", "<cmd>lsp restart<cr>", "Restart LSP")
    bmap("n", "<leader>li", "<cmd>checkhealth vim.lsp<cr>", "LSP Health Info")
  end,
})
