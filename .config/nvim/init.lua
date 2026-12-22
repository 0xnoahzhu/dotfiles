-- =============================================================================
-- Neovim 0.13+ Entrypoint (100% Native UI + vim.loader + vim.pack + Native LSP)
-- =============================================================================

_G._nvim_start_hrtime = vim.uv.hrtime()

if vim.loader then
  vim.loader.enable()
end

-- Detect docker-compose YAML files automatically for docker_compose_language_service
vim.filetype.add({
  filename = {
    ["docker-compose.yml"] = "yaml.docker-compose",
    ["docker-compose.yaml"] = "yaml.docker-compose",
    ["compose.yml"] = "yaml.docker-compose",
    ["compose.yaml"] = "yaml.docker-compose",
  },
})

require("core.options")
require("core.theme").setup()
require("core.notify").setup()
require("core.cmdline").setup()
require("core.statusline").setup()
require("core.hover").setup()
require("core.picker").setup()
require("core.explorer").setup()
require("core.completion").setup()
require("core.git").setup()
require("core.jump").setup()
require("core.tools").setup()
require("core.image").setup()
require("core.markdown").setup()
require("core.help").setup()
require("core.dashboard").setup()
require("core.keymaps")
require("core.autocmds")

-- Bootstrap headless non-UI engines via Neovim 0.13 `vim.pack` + lazy triggers
require("core.pack").setup({
  "plugins",
})

-- Enable native LSP servers (auto-loaded on demand from ~/.config/nvim/lsp/<name>.lua)
vim.lsp.config("*", {
  root_markers = { ".git" },
})

vim.lsp.enable({
  "bashls",
  "buf_ls",
  "cssls",
  "docker_compose_language_service",
  "dockerls",
  "eslint",
  "gopls",
  "html",
  "jsonls",
  "lua_ls",
  "marksman",
  "pyright",
  "ruff",
  "rust_analyzer",
  "tailwindcss",
  "vtsls",
})
