-- =============================================================================
-- Headless Non-UI Plugins Only (All UI Is 100% Native in `lua/core/*`)
-- =============================================================================
-- Retained engines (5 total, 0 loaded at startup):
--   1. nvim-treesitter : Grammar compiler & incremental AST queries
--   2. conform.nvim    : Async format-on-save dispatcher
--   3. nvim-surround   : `ys` / `cs` / `ds` text-object surround operators
--   4. nvim-autopairs  : Bracket/quote pairing on InsertEnter
--   5. obsidian.nvim   : Markdown vault commands (`ui.enable = false`)

return {
  {
    "nvim-treesitter/nvim-treesitter",
    event = { "BufReadPost", "BufNewFile" },
    cmd = { "TSInstall", "TSUpdate", "TSInstallInfo" },
    build = function()
      pcall(vim.cmd.TSUpdate)
    end,
    config = function()
      local parsers = {
        "bash",
        "css",
        "dockerfile",
        "go",
        "gomod",
        "gosum",
        "html",
        "javascript",
        "json",
        "lua",
        "markdown",
        "markdown_inline",
        "proto",
        "python",
        "regex",
        "rust",
        "toml",
        "tsx",
        "typescript",
        "yaml",
      }

      local has_legacy, legacy = pcall(require, "nvim-treesitter.configs")
      if has_legacy then
        legacy.setup({
          ensure_installed = parsers,
          auto_install = true,
          highlight = { enable = true },
          indent = { enable = true },
        })
      else
        local ok, ts = pcall(require, "nvim-treesitter")
        if ok then
          if type(ts.setup) == "function" then
            ts.setup({})
          end
          if type(ts.install) == "function" then
            local installed = {}
            if type(ts.get_installed) == "function" then
              for _, lang in ipairs(ts.get_installed()) do
                installed[lang] = true
              end
            end
            local missing = {}
            for _, lang in ipairs(parsers) do
              if not installed[lang] and not pcall(vim.treesitter.language.add, lang) then
                missing[#missing + 1] = lang
              end
            end
            if #missing > 0 and vim.fn.executable("tree-sitter") == 1 then
              pcall(ts.install, missing)
            end
          end
        end
      end
    end,
  },

  {
    "stevearc/conform.nvim",
    event = { "BufWritePre" },
    cmd = { "ConformInfo" },
    keys = {
      {
        "<leader>cf",
        function()
          require("conform").format({ async = true, lsp_format = "fallback" })
        end,
        mode = { "n", "x" },
        desc = "Format buffer",
      },
      {
        "<leader>lf",
        function()
          require("conform").format({ async = true, lsp_format = "fallback" })
        end,
        mode = { "n", "x" },
        desc = "Format buffer",
      },
    },
    config = function()
      require("conform").setup({
        notify_on_error = false,
        format_on_save = function(bufnr)
          if vim.g.disable_autoformat or vim.b[bufnr].disable_autoformat or vim.b[bufnr].bigfile then
            return nil
          end
          return { timeout_ms = 1500, lsp_format = "fallback" }
        end,
        formatters_by_ft = {
          bash = { "shfmt" },
          css = { "prettierd", "prettier", stop_after_first = true },
          go = { "gofumpt", "gofmt", stop_after_first = true },
          html = { "prettierd", "prettier", stop_after_first = true },
          javascript = { "prettierd", "prettier", stop_after_first = true },
          javascriptreact = { "prettierd", "prettier", stop_after_first = true },
          json = { "prettierd", "prettier", stop_after_first = true },
          jsonc = { "prettierd", "prettier", stop_after_first = true },
          lua = { "stylua" },
          markdown = { "prettierd", "prettier", stop_after_first = true },
          proto = { "buf" },
          python = { "ruff_organize_imports", "ruff_format" },
          rust = { "rustfmt" },
          sh = { "shfmt" },
          typescript = { "prettierd", "prettier", stop_after_first = true },
          typescriptreact = { "prettierd", "prettier", stop_after_first = true },
          yaml = { "prettierd", "prettier", stop_after_first = true },
        },
      })
    end,
  },

  {
    "kylechui/nvim-surround",
    event = { "BufReadPost", "BufNewFile" },
    config = function()
      require("nvim-surround").setup()
    end,
  },

  {
    "windwp/nvim-autopairs",
    event = { "InsertEnter" },
    config = function()
      require("nvim-autopairs").setup({
        check_ts = true,
        map_cr = false, -- Handled cleanly in `core.completion` so completion + autopairs coexist
        fast_wrap = {},
      })
    end,
  },

  {
    "obsidian-nvim/obsidian.nvim",
    ft = { "markdown" },
    cmd = { "Obsidian" },
    keys = {
      { "<leader>co", "<cmd>Obsidian open<cr>", desc = "Open in Obsidian" },
    },
    config = function()
      local workspaces = {}
      local vaults_json = vim.env.OBSIDIAN_VAULTS
      if vaults_json and vaults_json ~= "" then
        local ok, tbl = pcall(vim.json.decode, vaults_json)
        if ok and type(tbl) == "table" then
          for name, path in pairs(tbl) do
            local expanded = vim.fn.expand(path)
            if vim.uv.fs_stat(expanded) then
              table.insert(workspaces, { name = name, path = expanded })
            end
          end
        end
      end
      if #workspaces == 0 then
        return
      end
      require("obsidian").setup({
        legacy_commands = false,
        workspaces = workspaces,
        ui = { enable = false },
      })
    end,
  },
}
