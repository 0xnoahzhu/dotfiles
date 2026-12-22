-- =============================================================================
-- Native 3:(V2+V3) Completion Engine (Compact Layout + 1px Sharp Square Border)
-- =============================================================================
-- Design 3:(V2 + V3 Combined):
--   - V2 minimal compact rows: colored symbol glyph (`ƒ`, `𝑥`, ``), clean name,
--     and short lowercase muted kind tag (`fn`, `method`, `prop`, `var`) on right
--   - V3 sharp 1px `#45475a` single-line square border (`pumborder = "single"`)
--     and sharp single-bordered Markdown documentation side popup
--   - Powered directly by Neovim 0.13 `vim.lsp.completion` + C `matchfuzzypos`

local M = {}

local theme = require("core.theme")
local protocol = vim.lsp.protocol

-- Map LSP CompletionItemKind integer -> { glyph, short_tag, hl_group }
local kind_specs = {
  [1]  = { "󰉿", "text",   "CmpKindText" },
  [2]  = { "ƒ", "method", "CmpKindFn" },
  [3]  = { "ƒ", "fn",     "CmpKindFn" },
  [4]  = { "", "ctor",   "CmpKindFn" },
  [5]  = { "", "field",  "CmpKindProp" },
  [6]  = { "𝑥", "var",    "CmpKindVar" },
  [7]  = { "", "class",  "CmpKindType" },
  [8]  = { "", "iface",  "CmpKindType" },
  [9]  = { "", "mod",    "CmpKindMod" },
  [10] = { "", "prop",   "CmpKindProp" },
  [11] = { "", "unit",   "CmpKindConst" },
  [12] = { "󰎠", "val",    "CmpKindConst" },
  [13] = { "", "enum",   "CmpKindType" },
  [14] = { "", "kw",     "CmpKindKw" },
  [15] = { "", "snip",   "CmpKindSnip" },
  [16] = { "■", "color",  "CmpKindColor" },
  [17] = { "󰈙", "file",   "CmpKindFile" },
  [18] = { "", "ref",    "CmpKindProp" },
  [19] = { "", "dir",    "CmpKindFile" },
  [20] = { "", "member", "CmpKindConst" },
  [21] = { "󰏿", "const",  "CmpKindConst" },
  [22] = { "󰆼", "struct", "CmpKindType" },
  [23] = { "", "event",  "CmpKindKw" },
  [24] = { "", "op",     "CmpKindKw" },
  [25] = { "", "tparam", "CmpKindType" },
}

function M.apply_highlights()
  local c = theme.palette
  local hl = function(name, val)
    vim.api.nvim_set_hl(0, name, val)
  end
  hl("CmpKindText",  { fg = c.overlay2 })
  hl("CmpKindFn",    { fg = c.blue, bold = true })
  hl("CmpKindVar",   { fg = c.flamingo })
  hl("CmpKindProp",  { fg = c.lavender })
  hl("CmpKindType",  { fg = c.yellow })
  hl("CmpKindMod",   { fg = c.sapphire })
  hl("CmpKindConst", { fg = c.peach })
  hl("CmpKindKw",    { fg = c.mauve })
  hl("CmpKindSnip",  { fg = c.green })
  hl("CmpKindColor", { fg = c.pink })
  hl("CmpKindFile",  { fg = c.sky })
end

local function convert_item(item)
  local spec = kind_specs[item.kind] or kind_specs[1]
  local clean_label = (item.label or ""):gsub("%s+", " ")
  if #clean_label > 38 then
    clean_label = clean_label:sub(1, 37) .. "…"
  end
  local out = {
    abbr = clean_label,
    kind = spec[1],
    menu = spec[2],
  }
  -- Preserve dynamic hex swatch highlight for Color items
  if item.kind ~= protocol.CompletionItemKind.Color then
    out.kind_hlgroup = spec[3]
  end
  return out
end

local function has_lsp_completion(bufnr)
  local clients = vim.lsp.get_clients({ bufnr = bufnr, method = "textDocument/completion" })
  return #clients > 0
end

local function buffer_word_complete()
  if vim.fn.pumvisible() ~= 0 then
    return
  end
  local col = vim.api.nvim_win_get_cursor(0)[2]
  local line = vim.api.nvim_get_current_line():sub(1, col)
  local prefix = line:match("[%w_]+$")
  if not prefix or #prefix < 2 then
    return
  end
  local seen = { [prefix] = true }
  local items = {}
  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  for _, l in ipairs(lines) do
    for w in l:gmatch("[%a_][%w_]*") do
      if #w >= 3 and not seen[w] then
        seen[w] = true
        items[#items + 1] = {
          word = w,
          abbr = w,
          kind = "󰉿",
          kind_hlgroup = "CmpKindText",
          menu = "buf",
          icase = 1,
          dup = 0,
        }
      end
    end
  end
  if #items == 0 then
    return
  end
  local matched = vim.fn.matchfuzzy(items, prefix, { key = "word" })
  if #matched > 0 then
    vim.fn.complete(col - #prefix + 1, vim.list_slice(matched, 1, 24))
  end
end

function M.setup()
  M.apply_highlights()
  local aug = vim.api.nvim_create_augroup("core_completion", { clear = true })

  vim.api.nvim_create_autocmd("ColorScheme", {
    group = aug,
    callback = M.apply_highlights,
  })

  -- Enable native LSP completion per client on attach
  vim.api.nvim_create_autocmd("LspAttach", {
    group = aug,
    callback = function(ev)
      local client = vim.lsp.get_client_by_id(ev.data.client_id)
      if not client or vim.b[ev.buf].bigfile then
        return
      end
      if client:supports_method("textDocument/completion", ev.buf) then
        vim.lsp.completion.enable(true, client.id, ev.buf, {
          autotrigger = true,
          convert = convert_item,
        })
      end
    end,
  })

  -- Debounced auto-trigger while typing identifier characters
  local timer = assert(vim.uv.new_timer())
  vim.api.nvim_create_autocmd("InsertCharPre", {
    group = aug,
    callback = function(ev)
      if vim.b[ev.buf].bigfile or vim.bo[ev.buf].buftype ~= "" then
        return
      end
      if vim.fn.pumvisible() ~= 0 then
        return
      end
      local ch = vim.v.char
      if not ch or not ch:match("^[%w_]$") then
        return
      end
      timer:stop()
      timer:start(35, 0, vim.schedule_wrap(function()
        if not vim.api.nvim_buf_is_valid(ev.buf) or vim.api.nvim_get_current_buf() ~= ev.buf then
          return
        end
        local mode = vim.api.nvim_get_mode().mode
        if mode ~= "i" and mode ~= "ic" then
          return
        end
        if vim.fn.pumvisible() ~= 0 then
          return
        end
        local col = vim.api.nvim_win_get_cursor(0)[2]
        local before = vim.api.nvim_get_current_line():sub(1, col)
        local prefix = before:match("[%w_]+$") or ""
        if #prefix == 0 then
          return
        end
        if has_lsp_completion(ev.buf) then
          vim.lsp.completion.get()
        elseif #prefix >= 2 then
          buffer_word_complete()
        end
      end))
    end,
  })

  -- Keymaps: C-j/C-k/Tab navigation, C-Space trigger, Enter confirm, Snippet jump
  local map = vim.keymap.set

  local function trigger_completion()
    if has_lsp_completion(0) then
      vim.lsp.completion.get()
    else
      buffer_word_complete()
    end
  end
  map("i", "<C-Space>", trigger_completion, { desc = "Trigger completion" })
  map("i", "<C-@>", trigger_completion, { desc = "Trigger completion" })

  map("i", "<C-j>", function()
    return vim.fn.pumvisible() == 1 and "<C-n>" or "<C-j>"
  end, { expr = true, replace_keycodes = true, desc = "Next completion item" })

  map("i", "<C-k>", function()
    if vim.fn.pumvisible() == 1 then
      return "<C-p>"
    end
    vim.schedule(function()
      require("core.hover").signature()
    end)
    return ""
  end, { expr = true, replace_keycodes = true, desc = "Prev completion item / Signature" })

  map("i", "<C-e>", function()
    return vim.fn.pumvisible() == 1 and "<C-e>" or "<End>"
  end, { expr = true, replace_keycodes = true, desc = "Cancel completion" })

  map({ "i", "s" }, "<Tab>", function()
    if vim.fn.pumvisible() == 1 then
      return "<C-n>"
    elseif vim.snippet.active({ direction = 1 }) then
      vim.schedule(function()
        vim.snippet.jump(1)
      end)
      return ""
    end
    return "<Tab>"
  end, { expr = true, replace_keycodes = true, desc = "Next item or snippet jump" })

  map({ "i", "s" }, "<S-Tab>", function()
    if vim.fn.pumvisible() == 1 then
      return "<C-p>"
    elseif vim.snippet.active({ direction = -1 }) then
      vim.schedule(function()
        vim.snippet.jump(-1)
      end)
      return ""
    end
    return "<S-Tab>"
  end, { expr = true, replace_keycodes = true, desc = "Prev item or snippet jump back" })

  -- Wrap `<CR>` cleanly without clobbering autopairs when no item is selected
  map("i", "<CR>", function()
    if vim.fn.pumvisible() == 1 and vim.fn.complete_info({ "selected" }).selected ~= -1 then
      return "<C-y>"
    end
    local ok, npairs = pcall(function()
      return package.loaded["nvim-autopairs"]
    end)
    if ok and npairs and type(npairs.autopairs_cr) == "function" then
      return npairs.autopairs_cr()
    end
    return "<CR>"
  end, { expr = true, replace_keycodes = true, desc = "Confirm completion or newline" })
end

return M
