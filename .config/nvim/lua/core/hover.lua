-- =============================================================================
-- Native 4:V2 Floating Cards (Frameless + Full-Height Left Accent Bar `▌`)
-- =============================================================================
-- Design 4:V2:
--   - Frameless `#181825` card (`border = "none"`) with zero wasted title bar
--   - Continuous full-height colored `▌ ` vertical accent bar down the left edge:
--       Blue   (#89b4fa): LSP Hover & Signature Help
--       Red    (#f38ba8): Diagnostic Error
--       Yellow (#f9e2af): Diagnostic Warning
--       Teal   (#94e2d5): Diagnostic Info / Hint
--       Green  (#a6e3a1): Git Hunk Diff & Git Blame
--   - Pressing `K` again jumps focus into the active card for scrolling/yanking

local M = {}

local theme = require("core.theme")
local ns = vim.api.nvim_create_namespace("core_hover_card")

local active_card = {
  win = nil,
  buf = nil,
  source_win = nil,
}

function M.apply_highlights()
  local c = theme.palette
  local hl = function(name, val)
    vim.api.nvim_set_hl(0, name, val)
  end
  hl("CardBg",        { fg = c.text, bg = c.mantle })
  hl("CardRule",      { fg = c.surface0, bg = c.mantle })
  hl("CardMuted",     { fg = c.overlay1, bg = c.mantle })
  hl("CardBarBlue",   { fg = c.blue, bg = c.mantle, bold = true })
  hl("CardBarRed",    { fg = c.red, bg = c.mantle, bold = true })
  hl("CardBarYellow", { fg = c.yellow, bg = c.mantle, bold = true })
  hl("CardBarTeal",   { fg = c.teal, bg = c.mantle, bold = true })
  hl("CardBarGreen",  { fg = c.green, bg = c.mantle, bold = true })
  hl("CardBarMauve",  { fg = c.mauve, bg = c.mantle, bold = true })
  hl("CardDiffAdd",   { fg = c.green, bg = c.diff_add })
  hl("CardDiffDel",   { fg = c.red, bg = c.diff_delete })
  hl("CardDiffHunk",  { fg = c.blue, bg = c.mantle, bold = true })
end

function M.close()
  if active_card.win and vim.api.nvim_win_is_valid(active_card.win) then
    pcall(vim.api.nvim_win_close, active_card.win, true)
  end
  active_card.win = nil
  active_card.buf = nil
  active_card.source_win = nil
end

local function clean_markdown_lines(raw_lines)
  local out = {}
  local in_fence = false
  local prev_blank = true
  for _, line in ipairs(raw_lines) do
    line = line:gsub("\r", "")
    local fence = line:match("^%s*```([%w_%-%.]*)")
    if fence ~= nil then
      in_fence = not in_fence
      if not in_fence and #out > 0 and out[#out] ~= "" then
        out[#out + 1] = "───"
      end
    else
      local is_blank = line:match("^%s*$") ~= nil
      if not (is_blank and prev_blank) then
        out[#out + 1] = is_blank and "" or line
      end
      prev_blank = is_blank
    end
  end
  while #out > 0 and (out[#out] == "" or out[#out] == "───") do
    table.remove(out)
  end
  return out
end

--- Open a 4:V2 left-bar frameless floating card near the cursor.
--- @param raw_lines string[]
--- @param opts? { bar_hl?: string, ft?: string, line_hls?: table<integer, string>, max_width?: integer, max_height?: integer, focus?: boolean, center?: boolean }
function M.open_card(raw_lines, opts)
  opts = opts or {}
  if not raw_lines or #raw_lines == 0 then
    return nil
  end

  M.close()

  local bar_hl = opts.bar_hl or "CardBarBlue"
  local max_w = math.min(opts.max_width or 74, math.max(32, vim.o.columns - 6))
  local max_h = math.min(opts.max_height or 20, math.max(6, vim.o.lines - 6))

  local display = {}
  local content_w = 16
  for _, l in ipairs(raw_lines) do
    if l == "───" then
      display[#display + 1] = "───"
    else
      local text = " " .. l .. " "
      content_w = math.max(content_w, vim.fn.strdisplaywidth(text))
      display[#display + 1] = text
    end
  end

  local width = math.min(max_w, content_w + 1) -- +1 for left `▌` virtual inline bar
  for i, l in ipairs(display) do
    if l == "───" then
      display[i] = " " .. string.rep("─", math.max(8, width - 3)) .. " "
    end
  end

  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].swapfile = false
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, display)
  vim.bo[buf].modifiable = false

  if opts.ft and opts.ft ~= "" then
    pcall(vim.treesitter.start, buf, opts.ft)
  end

  -- Estimate wrapped height
  local est_rows = 0
  local inner_w = math.max(10, width - 1)
  for _, l in ipairs(display) do
    local dw = math.max(1, vim.fn.strdisplaywidth(l))
    est_rows = est_rows + math.ceil(dw / inner_w)
  end
  local height = math.max(1, math.min(max_h, est_rows))

  local src_win = vim.api.nvim_get_current_win()
  local win_cfg
  if opts.center then
    win_cfg = {
      relative = "editor",
      row = math.max(1, math.floor((vim.o.lines - height) * 0.45)),
      col = math.max(0, math.floor((vim.o.columns - width) / 2)),
      width = width,
      height = height,
      style = "minimal",
      border = "none",
      zindex = 180,
    }
  else
    -- Place below cursor unless near bottom of viewport
    local win_row = vim.fn.winline()
    local row = 1
    if win_row + height + 2 > vim.o.lines then
      row = -height
    end
    win_cfg = {
      relative = "cursor",
      row = row,
      col = 0,
      width = width,
      height = height,
      style = "minimal",
      border = "none",
      zindex = 80,
    }
  end

  local win = vim.api.nvim_open_win(buf, opts.focus == true, win_cfg)

  vim.wo[win].wrap = true
  vim.wo[win].linebreak = true
  vim.wo[win].conceallevel = 2
  vim.wo[win].winhighlight = "Normal:CardBg,NormalFloat:CardBg"

  -- Attach full-height continuous left `▌` accent bar + optional line highlights
  for i = 1, #display do
    vim.api.nvim_buf_set_extmark(buf, ns, i - 1, 0, {
      virt_text = { { "▌", bar_hl } },
      virt_text_pos = "inline",
      priority = 200,
    })
    if raw_lines[i] == "───" then
      vim.api.nvim_buf_set_extmark(buf, ns, i - 1, 0, {
        end_row = i - 1,
        end_col = #display[i],
        hl_group = "CardRule",
        priority = 150,
      })
    elseif opts.line_hls and opts.line_hls[i] then
      vim.api.nvim_buf_set_extmark(buf, ns, i - 1, 0, {
        end_row = i - 1,
        end_col = #display[i],
        hl_group = opts.line_hls[i],
        hl_eol = true,
        priority = 150,
      })
    end
  end

  vim.keymap.set("n", "q", M.close, { buffer = buf, silent = true, nowait = true })
  vim.keymap.set("n", "<Esc>", M.close, { buffer = buf, silent = true, nowait = true })

  active_card.win = win
  active_card.buf = buf
  active_card.source_win = src_win

  local close_aug = vim.api.nvim_create_augroup("core_hover_autoclose", { clear = true })
  vim.api.nvim_create_autocmd({ "CursorMoved", "InsertEnter", "BufLeave" }, {
    group = close_aug,
    callback = function()
      local cur = vim.api.nvim_get_current_win()
      if cur == active_card.win then
        return
      end
      vim.api.nvim_clear_autocmds({ group = close_aug })
      M.close()
    end,
  })

  return win, buf
end

function M.hover()
  -- Pressing K while hover card is already visible focuses it for scrolling/copying
  if active_card.win and vim.api.nvim_win_is_valid(active_card.win) then
    vim.api.nvim_set_current_win(active_card.win)
    return
  end

  local bufnr = vim.api.nvim_get_current_buf()
  local clients = vim.lsp.get_clients({ bufnr = bufnr, method = "textDocument/hover" })
  if #clients == 0 then
    -- Fallback to Vim help keyword lookup for vim/lua runtime docs
    local word = vim.fn.expand("<cword>")
    if word ~= "" and (vim.bo[bufnr].filetype == "vim" or vim.bo[bufnr].filetype == "help") then
      pcall(vim.cmd.help, word)
    end
    return
  end

  local params = vim.lsp.util.make_position_params(0, clients[1].offset_encoding)
  vim.lsp.buf_request_all(bufnr, "textDocument/hover", params, function(results)
    local md = {}
    for _, res in pairs(results or {}) do
      if res.result and res.result.contents then
        local lines = vim.lsp.util.convert_input_to_markdown_lines(res.result.contents)
        if #lines > 0 then
          if #md > 0 then
            md[#md + 1] = "───"
          end
          vim.list_extend(md, lines)
        end
      end
    end
    local cleaned = clean_markdown_lines(md)
    if #cleaned == 0 then
      require("core.notify").send("No hover documentation", vim.log.levels.INFO)
      return
    end
    M.open_card(cleaned, { bar_hl = "CardBarBlue", ft = "markdown" })
  end)
end

function M.signature()
  local bufnr = vim.api.nvim_get_current_buf()
  local clients = vim.lsp.get_clients({ bufnr = bufnr, method = "textDocument/signatureHelp" })
  if #clients == 0 then
    return
  end
  local params = vim.lsp.util.make_position_params(0, clients[1].offset_encoding)
  vim.lsp.buf_request_all(bufnr, "textDocument/signatureHelp", params, function(results)
    for _, res in pairs(results or {}) do
      local r = res.result
      if r and r.signatures and #r.signatures > 0 then
        local lines = vim.lsp.util.convert_signature_help_to_markdown_lines(
          r,
          vim.bo[bufnr].filetype,
          clients[1].server_capabilities.signatureHelpProvider and clients[1].server_capabilities.signatureHelpProvider.triggerCharacters
        )
        if lines and #lines > 0 then
          M.open_card(clean_markdown_lines(lines), { bar_hl = "CardBarBlue", ft = "markdown" })
          return
        end
      end
    end
  end)
end

function M.line_diagnostics()
  local lnum = vim.api.nvim_win_get_cursor(0)[1] - 1
  local diags = vim.diagnostic.get(0, { lnum = lnum })
  if #diags == 0 then
    diags = vim.diagnostic.get(0)
    if #diags == 0 then
      require("core.notify").send("No diagnostics in buffer", vim.log.levels.INFO)
      return
    end
    return
  end

  table.sort(diags, function(a, b)
    return (a.severity or 4) < (b.severity or 4)
  end)

  local top_sev = diags[1].severity or vim.diagnostic.severity.INFO
  local bar_map = {
    [vim.diagnostic.severity.ERROR] = "CardBarRed",
    [vim.diagnostic.severity.WARN]  = "CardBarYellow",
    [vim.diagnostic.severity.INFO]  = "CardBarTeal",
    [vim.diagnostic.severity.HINT]  = "CardBarTeal",
  }
  local sev_hl = {
    [vim.diagnostic.severity.ERROR] = "DiagnosticError",
    [vim.diagnostic.severity.WARN]  = "DiagnosticWarn",
    [vim.diagnostic.severity.INFO]  = "DiagnosticInfo",
    [vim.diagnostic.severity.HINT]  = "DiagnosticHint",
  }
  local sev_icon = {
    [vim.diagnostic.severity.ERROR] = " ",
    [vim.diagnostic.severity.WARN]  = " ",
    [vim.diagnostic.severity.INFO]  = " ",
    [vim.diagnostic.severity.HINT]  = " ",
  }

  local lines = {}
  local line_hls = {}
  for idx, d in ipairs(diags) do
    if idx > 1 then
      lines[#lines + 1] = "───"
    end
    local msg_lines = vim.split(d.message or "", "\n", { plain = true })
    for m_idx, ml in ipairs(msg_lines) do
      local prefix = m_idx == 1 and (sev_icon[d.severity] or "• ") or "  "
      lines[#lines + 1] = prefix .. ml
      if m_idx == 1 then
        line_hls[#lines] = sev_hl[d.severity]
      end
    end
    local meta = {}
    if d.source and d.source ~= "" then
      meta[#meta + 1] = d.source
    end
    if d.code and tostring(d.code) ~= "" then
      meta[#meta + 1] = "[" .. tostring(d.code) .. "]"
    end
    if #meta > 0 then
      lines[#lines + 1] = "  " .. table.concat(meta, " ")
      line_hls[#lines] = "CardMuted"
    end
  end

  M.open_card(lines, {
    bar_hl = bar_map[top_sev] or "CardBarTeal",
    line_hls = line_hls,
  })
end

function M.jump_diagnostic(count, severity)
  vim.diagnostic.jump({ count = count, severity = severity, float = false })
  vim.schedule(function()
    M.line_diagnostics()
  end)
end

function M.setup()
  M.apply_highlights()
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("core_hover_hl", { clear = true }),
    callback = M.apply_highlights,
  })
end

return M
