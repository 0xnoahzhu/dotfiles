-- =============================================================================
-- Native `:Tools` Status Inspector (Zero Mason Runtime Overhead)
-- =============================================================================

local M = {}

local expected_tools = {
  -- LSP Servers (16)
  { bin = "vtsls",                         role = "LSP (TypeScript / JavaScript)" },
  { bin = "vscode-eslint-language-server", role = "LSP (ESLint)" },
  { bin = "vscode-html-language-server",   role = "LSP (HTML)" },
  { bin = "vscode-css-language-server",    role = "LSP (CSS / SCSS)" },
  { bin = "tailwindcss-language-server",   role = "LSP (Tailwind CSS)" },
  { bin = "gopls",                         role = "LSP (Go)" },
  { bin = "rust-analyzer",                 role = "LSP (Rust)" },
  { bin = "pyright-langserver",            role = "LSP (Python Types)" },
  { bin = "ruff",                          role = "LSP + Formatter (Python)" },
  { bin = "lua-language-server",           role = "LSP (Lua)" },
  { bin = "vscode-json-language-server",   role = "LSP (JSON)" },
  { bin = "marksman",                      role = "LSP (Markdown)" },
  { bin = "bash-language-server",          role = "LSP (Bash / Zsh)" },
  { bin = "docker-langserver",             role = "LSP (Dockerfile)" },
  { bin = "docker-compose-langserver",     role = "LSP (Docker Compose)" },
  { bin = "buf",                           role = "LSP + Formatter (Protobuf)" },
  -- Formatters & Search CLI
  { bin = "prettierd",                     role = "Formatter (Web / JSON / MD / YAML)" },
  { bin = "stylua",                        role = "Formatter (Lua)" },
  { bin = "gofumpt",                       role = "Formatter (Go)" },
  { bin = "rustfmt",                       role = "Formatter (Rust)" },
  { bin = "shfmt",                         role = "Formatter (Shell)" },
  { bin = "rg",                            role = "Search (ripgrep)" },
  { bin = "fd",                            role = "File Finder (fd)" },
  { bin = "tree-sitter",                   role = "Parser Compiler (tree-sitter-cli)" },
}

function M.show()
  local lines = { "Toolchain Status (LSP, Formatters & CLI)", "───" }
  local line_hls = { [1] = "CardDiffHunk" }
  local ok_count = 0
  for _, t in ipairs(expected_tools) do
    local found = vim.fn.executable(t.bin) == 1
    if found then
      ok_count = ok_count + 1
    end
    local icon = found and "✓ " or "✗ "
    lines[#lines + 1] = string.format("%s%-32s %s", icon, t.bin, t.role)
    line_hls[#lines] = found and "DiagnosticOk" or "DiagnosticError"
  end
  lines[1] = string.format("Toolchain Status  (%d/%d ready)", ok_count, #expected_tools)

  require("core.hover").open_card(lines, {
    bar_hl = ok_count == #expected_tools and "CardBarGreen" or "CardBarYellow",
    line_hls = line_hls,
    max_width = 76,
    max_height = math.min(#lines, math.max(10, vim.o.lines - 6)),
    focus = true,
    center = true,
  })
end

function M.setup()
  vim.api.nvim_create_user_command("Tools", M.show, { desc = "Show LSP & Formatter toolchain status" })
  vim.keymap.set("n", "<leader>lt", M.show, { desc = "Toolchain Status" })
end

return M
