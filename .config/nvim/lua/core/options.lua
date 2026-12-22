-- =============================================================================
-- Core Editor Options (Neovim 0.13+)
-- =============================================================================

vim.g.mapleader = " "
vim.g.maplocalleader = " "

-- Disable unused built-in providers and legacy runtime plugins for fast startup
vim.g.loaded_perl_provider = 0
vim.g.loaded_ruby_provider = 0
vim.g.loaded_node_provider = 0
vim.g.loaded_python3_provider = 0
for _, plugin in ipairs({
  "gzip",
  "netrw",
  "netrwPlugin",
  "nvim_dir_plugin",
  "nvim_zip_plugin",
  "tar",
  "tarPlugin",
  "tohtml",
  "tutor",
  "tutor_mode_plugin",
  "zip",
  "zipPlugin",
}) do
  vim.g["loaded_" .. plugin] = 1
end

-- System & language toolchains (Go, Cargo, Node, Homebrew, etc.) are inherited
-- from Zsh (`~/.config/zsh/conf.d/*`). Only ensure Neovim's own internal
-- `stdpath("data")/mason/bin` is reachable even in non-interactive shells.
local mason_bin = vim.fn.stdpath("data") .. "/mason/bin"
if vim.uv.fs_stat(mason_bin) and not (vim.env.PATH or ""):find(mason_bin, 1, true) then
  vim.env.PATH = mason_bin .. ":" .. (vim.env.PATH or "")
end

local o = vim.o

-- UI & Sharp Square Borders
o.termguicolors = true
o.number = true
o.relativenumber = true
o.cursorline = true
o.signcolumn = "yes"
o.laststatus = 3
o.showmode = false
o.showcmd = false
o.ruler = false
o.cmdheight = 0
o.pumheight = 12
o.pumblend = 0
o.winblend = 0
o.completeopt = "menu,menuone,noinsert,fuzzy,popup"
o.wildoptions = "pum,fuzzy"
o.winborder = "single"
o.pumborder = "single"

-- Editing & Indentation
o.expandtab = true
o.shiftwidth = 2
o.tabstop = 2
o.softtabstop = 2
o.smartindent = true
o.wrap = false
o.linebreak = true
o.scrolloff = 8
o.sidescrolloff = 8
o.virtualedit = "block"
o.inccommand = "split"

-- Search
o.ignorecase = true
o.smartcase = true
o.hlsearch = false
o.incsearch = true

-- Splits, Mouse & Clipboard
o.splitright = true
o.splitbelow = true
o.mouse = "a"
o.clipboard = "unnamedplus"

-- Files, Undo & Responsiveness
o.backup = false
o.writebackup = false
o.swapfile = false
o.undofile = true
o.undolevels = 10000
o.updatetime = 200
o.timeout = true
o.timeoutlen = 1000
o.ttimeoutlen = 10
o.confirm = true
vim.opt.shortmess:append("WIcC")
o.fillchars = "foldopen:▾,foldclose:▸,fold: ,foldsep: ,diff:╱,eob: "
o.list = true
o.listchars = "tab:  ,trail:·,nbsp:␣"
