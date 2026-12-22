-- =============================================================================
-- Core Keymaps & Native Tmux Split Navigation
-- =============================================================================

local map = vim.keymap.set

-- Reserve <Space> strictly as Leader so tapping Space never drifts cursor right
map({ "n", "x" }, "<Space>", "<Nop>", { silent = true })

-- Better j/k across wrapped lines
map({ "n", "x" }, "j", "v:count == 0 ? 'gj' : 'j'", { expr = true, silent = true })
map({ "n", "x" }, "k", "v:count == 0 ? 'gk' : 'k'", { expr = true, silent = true })

-- Native Neovim <-> Tmux Seamless Split Navigation (Zero Plugin)
local tmux_dir = { h = "-L", j = "-D", k = "-U", l = "-R" }
local function navigate_split(dir)
  local cur_win = vim.api.nvim_get_current_win()
  vim.cmd.wincmd(dir)
  if vim.api.nvim_get_current_win() == cur_win and vim.env.TMUX then
    vim.system({ "tmux", "select-pane", tmux_dir[dir] })
  end
end

map("n", "<C-h>", function() navigate_split("h") end, { desc = "Navigate left split/pane" })
map("n", "<C-j>", function() navigate_split("j") end, { desc = "Navigate down split/pane" })
map("n", "<C-k>", function() navigate_split("k") end, { desc = "Navigate up split/pane" })
map("n", "<C-l>", function() navigate_split("l") end, { desc = "Navigate right split/pane" })

-- Command-line pum navigation with Ctrl-j / Ctrl-k
map("c", "<C-j>", function()
  return vim.fn.wildmenumode() == 1 and "<C-n>" or "<Down>"
end, { expr = true, desc = "Next wildmenu item" })
map("c", "<C-k>", function()
  return vim.fn.wildmenumode() == 1 and "<C-p>" or "<Up>"
end, { expr = true, desc = "Prev wildmenu item" })

-- Clear search highlight & save
map("n", "<Esc>", "<cmd>nohlsearch<cr>", { desc = "Clear search highlights" })
map({ "i", "x", "n", "s" }, "<C-s>", "<cmd>w<cr><esc>", { desc = "Save file" })

-- Move lines up/down (Normal, Insert, and Visual `x` without touching Select mode `s`)
map("n", "<A-j>", "<cmd>execute 'move .+' . v:count1<cr>==", { desc = "Move line down" })
map("n", "<A-k>", "<cmd>execute 'move .-' . (v:count1 + 1)<cr>==", { desc = "Move line up" })
map("i", "<A-j>", "<esc><cmd>m .+1<cr>==gi", { desc = "Move line down" })
map("i", "<A-k>", "<esc><cmd>m .-2<cr>==gi", { desc = "Move line up" })
map("x", "<A-j>", ":m '>+1<cr>gv=gv", { silent = true, desc = "Move selection down" })
map("x", "<A-k>", ":m '<-2<cr>gv=gv", { silent = true, desc = "Move selection up" })

-- Stay in visual mode when indenting (`x` only so snippet Select mode `s` stays clean)
map("x", "<", "<gv", { desc = "Indent left" })
map("x", ">", ">gv", { desc = "Indent right" })

-- Consistent n / N search direction
map("n", "n", "'Nn'[v:searchforward].'zv'", { expr = true, desc = "Next search result" })
map({ "x", "o" }, "n", "'Nn'[v:searchforward]", { expr = true, desc = "Next search result" })
map("n", "N", "'nN'[v:searchforward].'zv'", { expr = true, desc = "Prev search result" })
map({ "x", "o" }, "N", "'nN'[v:searchforward]", { expr = true, desc = "Prev search result" })
map({ "n", "x" }, "gw", "*N", { desc = "Search word under cursor" })

-- Buffers
map("n", "<S-h>", "<cmd>bprevious<cr>", { desc = "Prev buffer" })
map("n", "<S-l>", "<cmd>bnext<cr>", { desc = "Next buffer" })
map("n", "[b", "<cmd>bprevious<cr>", { desc = "Prev buffer" })
map("n", "]b", "<cmd>bnext<cr>", { desc = "Next buffer" })
map("n", "<leader>bb", "<cmd>e #<cr>", { desc = "Switch to alternate buffer" })
map("n", "<leader>fn", "<cmd>enew<cr>", { desc = "New empty file" })

-- Smart Split Helper (converts Dashboard cleanly into real editor splits)
local zoom_saved = nil
local function smart_split(vertical)
  local cur_buf = vim.api.nvim_get_current_buf()
  local ft = vim.bo[cur_buf].filetype
  if ft == "dashboard" or ft == "explorer_backdrop" then
    vim.cmd("enew")
    if vertical then
      vim.cmd("vnew")
    else
      vim.cmd("new")
    end
  else
    if vertical then
      vim.cmd("vsplit")
    else
      vim.cmd("split")
    end
  end
end

local function toggle_zoom()
  if zoom_saved and #vim.api.nvim_tabpage_list_wins(0) > 1 then
    vim.cmd(zoom_saved)
    zoom_saved = nil
  elseif #vim.api.nvim_tabpage_list_wins(0) > 1 then
    zoom_saved = vim.fn.winrestcmd()
    vim.cmd("wincmd | | wincmd _")
  end
end

-- Windows & Splits (supports <Space>|, <Space>\, <Space>-, <Space>w*, and <Space>s*)
map("n", "<leader>|", function() smart_split(true) end, { desc = "Split window right" })
map("n", "<leader>\\", function() smart_split(true) end, { desc = "Split window right" })
map("n", "<leader>-", function() smart_split(false) end, { desc = "Split window below" })
map("n", "<leader>w|", function() smart_split(true) end, { desc = "Split window right" })
map("n", "<leader>wv", function() smart_split(true) end, { desc = "Split window right" })
map("n", "<leader>w-", function() smart_split(false) end, { desc = "Split window below" })
map("n", "<leader>ws", function() smart_split(false) end, { desc = "Split window below" })
map("n", "<leader>ww", "<C-w>p", { desc = "Other window" })
map("n", "<leader>wd", "<C-w>c", { desc = "Close window" })
map("n", "<leader>wx", "<C-w>c", { desc = "Close window" })
map("n", "<leader>w=", "<C-w>=", { desc = "Equalize split sizes" })
map("n", "<leader>wm", toggle_zoom, { desc = "Toggle split zoom" })

map("n", "<leader>sv", function() smart_split(true) end, { desc = "Split window right" })
map("n", "<leader>sh", function() smart_split(false) end, { desc = "Split window below" })
map("n", "<leader>sx", "<C-w>c", { desc = "Close window" })
map("n", "<leader>se", "<C-w>=", { desc = "Equalize split sizes" })
map("n", "<leader>sm", toggle_zoom, { desc = "Toggle split zoom" })

-- Window Resize (both Option+Arrows and Ctrl+Arrows)
for _, mod in ipairs({ "A", "C" }) do
  map("n", "<" .. mod .. "-Up>", "<cmd>resize +2<cr>", { desc = "Increase window height" })
  map("n", "<" .. mod .. "-Down>", "<cmd>resize -2<cr>", { desc = "Decrease window height" })
  map("n", "<" .. mod .. "-Left>", "<cmd>vertical resize -2<cr>", { desc = "Decrease window width" })
  map("n", "<" .. mod .. "-Right>", "<cmd>vertical resize +2<cr>", { desc = "Increase window width" })
end

-- Tabs (preserved from main branch)
map("n", "<leader><tab>l", "<cmd>tablast<cr>", { desc = "Last Tab" })
map("n", "<leader><tab>f", "<cmd>tabfirst<cr>", { desc = "First Tab" })
map("n", "<leader><tab><tab>", "<cmd>tabnew<cr>", { desc = "New Tab" })
map("n", "<leader><tab>]", "<cmd>tabnext<cr>", { desc = "Next Tab" })
map("n", "<leader><tab>d", "<cmd>tabclose<cr>", { desc = "Close Tab" })
map("n", "<leader><tab>[", "<cmd>tabprevious<cr>", { desc = "Previous Tab" })

-- Quickfix & Diagnostics (4:V2 Left-Bar Floating Cards)
local hover = function() return require("core.hover") end
map("n", "[q", "<cmd>cprev<cr>", { desc = "Prev quickfix" })
map("n", "]q", "<cmd>cnext<cr>", { desc = "Next quickfix" })
map("n", "<leader>cd", function() hover().line_diagnostics() end, { desc = "Line diagnostics" })
map("n", "]d", function() hover().jump_diagnostic(1) end, { desc = "Next diagnostic" })
map("n", "[d", function() hover().jump_diagnostic(-1) end, { desc = "Prev diagnostic" })
map("n", "]e", function() hover().jump_diagnostic(1, vim.diagnostic.severity.ERROR) end, { desc = "Next error" })
map("n", "[e", function() hover().jump_diagnostic(-1, vim.diagnostic.severity.ERROR) end, { desc = "Prev error" })
map("n", "]w", function() hover().jump_diagnostic(1, vim.diagnostic.severity.WARN) end, { desc = "Next warning" })
map("n", "[w", function() hover().jump_diagnostic(-1, vim.diagnostic.severity.WARN) end, { desc = "Prev warning" })

-- Native 1:V3 Picker, 2:V3 Explorer & Fullscreen Lazygit Keymaps
local picker = function() return require("core.picker") end
local explorer = function() return require("core.explorer") end

map("n", "<leader><space>", function() picker().files() end, { desc = "Find Files" })
map("n", "<leader>ff", function() picker().files() end, { desc = "Find Files" })
map("n", "<leader>fg", function() picker().grep() end, { desc = "Live Grep" })
map("n", "<leader>ft", function() picker().grep() end, { desc = "Live Grep" })
map("n", "<leader>/", function() picker().grep() end, { desc = "Live Grep" })
map({ "n", "x" }, "<leader>fw", function() picker().grep_word() end, { desc = "Grep Word / Selection" })
map("n", "<leader>fb", function() picker().buffers() end, { desc = "Buffers" })
map("n", "<leader>fr", function() picker().recent() end, { desc = "Recent Files" })
map("n", "<leader>fd", function() picker().diagnostics() end, { desc = "Workspace Diagnostics" })
map("n", "<leader>xx", function() picker().diagnostics({ bufnr = 0 }) end, { desc = "Buffer Diagnostics" })
map("n", "<leader>xX", function() picker().diagnostics() end, { desc = "Workspace Diagnostics" })
map("n", "<leader>fs", function() picker().lsp_symbols() end, { desc = "Document Symbols" })
map("n", "<leader>fS", function() picker().lsp_symbols() end, { desc = "Document Symbols" })
map("n", "<leader>fh", function() picker().help() end, { desc = "Help Pages" })
map("n", "<leader>fk", function() picker().keymaps() end, { desc = "Keymaps" })
map("n", "<leader>fC", function() picker().commands() end, { desc = "Commands" })
map("n", "<leader>fc", function() require("core.theme").pick() end, { desc = "Switch UI Theme" })

map("n", "<leader>e", function() explorer().toggle() end, { desc = "Toggle File Explorer" })
map("n", "-", function() explorer().open(vim.api.nvim_buf_get_name(0)) end, { desc = "Reveal in File Explorer" })
map("n", "<leader>gg", function() explorer().lazygit() end, { desc = "Open Lazygit" })
map("n", "<leader>bd", function() explorer().bufdelete() end, { desc = "Delete Buffer" })

-- Package Manager Shortcuts (vim.pack)
map("n", "<leader>pu", "<cmd>packupdate<cr>", { desc = "Update plugins (vim.pack)" })
map("n", "<leader>ps", "<cmd>packupdate ++offline<cr>", { desc = "Plugin status (vim.pack)" })

-- UI Toggles
map("n", "<leader>uh", function()
  local cur = vim.lsp.inlay_hint.is_enabled({ bufnr = 0 })
  vim.lsp.inlay_hint.enable(not cur, { bufnr = 0 })
end, { desc = "Toggle LSP inlay hints" })

map("n", "<leader>uf", function()
  vim.g.disable_autoformat = not vim.g.disable_autoformat
  vim.notify("Format on save: " .. (vim.g.disable_autoformat and "OFF" or "ON"))
end, { desc = "Toggle format on save" })
