-- =============================================================================
-- Native 7:V7 Statusline In-Place Morph Command Rail (`:`, `/`, `?`, `=`)
-- =============================================================================
-- Design 7:V7 (Refined Tight Proportion):
--   - Zero floating popups in the middle of the screen!
--   - Zero extra bottom row (`cmdheight = 0` stays permanently 0)!
--   - Pressing `:`, `/`, `?`, or `=` morphs the bottom statusline row in-place
--     into a clean `#11111b` command rail anchored by a compact 3-cell square
--     tile (`[ : ]`, `[ / ]`, `[ ? ]`, `[ = ]` — exact same 3-cell width as
--     Tmux's `[ 1 ]` tab tile at the top-left):
--       `[ : ] edit lua/core/th█                         Tab:complete [ 24:8 ]`
--       `[ / ] palette█                                      1/3 hits [ 24:8 ]`
--       `[ : ] %s/palette/colors/g█                      live preview [ 24:8 ]`
--   - Native `<Tab>` completion (`wildoptions = "pum"`, `pumborder = "single"`)
--     pops upward cleanly above the bottom rail, and `<CR>` / `<Esc>` restores
--     the `5:V1` statusline immediately.

local M = {}

local api, fn = vim.api, vim.fn
local theme = require("core.theme")

local ui_ns = api.nvim_create_namespace("core_ext_cmdline")
local hl_ns = api.nvim_create_namespace("core_cmdline_hl")

local state = {
  attached = false,
  buf = -1,
  win = -1,
  level = 0,
  srow = 0,
  erow = 0,
  prefix_len = 0,
  cmdbuff = "",
  firstc = "",
  source_win = -1,
  block_lines = {},
  redrawing = false,
}

function M.apply_highlights()
  local c = theme.palette
  local hl = function(name, val)
    api.nvim_set_hl(0, name, val)
  end
  local bfg = c.badge_fg or c.crust
  hl("CmdRailBg",     { fg = c.text, bg = c.crust })
  hl("CmdRailHint",   { fg = c.overlay0, bg = c.crust })
  hl("CmdRailBlock",  { fg = c.overlay1, bg = c.crust })
  hl("CmdRailPrompt", { fg = c.peach, bg = c.crust, bold = true })
  hl("CmdRailPos",    { fg = bfg, bg = c.teal, bold = true })

  hl("CmdTilePeach",  { fg = bfg, bg = c.peach, bold = true })
  hl("CmdTileBlue",   { fg = bfg, bg = c.blue, bold = true })
  hl("CmdTileMauve",  { fg = bfg, bg = c.mauve, bold = true })
  hl("CmdTileGreen",  { fg = bfg, bg = c.green, bold = true })
  hl("CmdTileRed",    { fg = bfg, bg = c.red, bold = true })
  hl("CmdTileTeal",   { fg = bfg, bg = c.teal, bold = true })
end

local function rail_geometry(total_rows)
  local cols = vim.o.columns
  local lines = vim.o.lines
  local height = math.max(1, math.min(8, total_rows or 1))
  local row = math.max(0, lines - height)
  return cols, height, row, 0
end

local function classify_mode(firstc, prompt, raw)
  if prompt and prompt ~= "" then
    return " › ", "CmdTilePeach", ""
  end

  if firstc == "/" then
    return " / ", "CmdTileBlue", "search"
  elseif firstc == "?" then
    return " ? ", "CmdTileMauve", "search"
  elseif firstc == "=" then
    return " = ", "CmdTileTeal", "expr"
  elseif firstc == "@" then
    return " @ ", "CmdTilePeach", ""
  end

  local trimmed = vim.trim(raw or "")
  if
    trimmed:match("^%%?s[/%#%@]")
    or trimmed:match("^'<,'>%s*s[/%#%@]")
    or trimmed:match("^%d+,%d+%s*s[/%#%@]")
  then
    return " : ", "CmdTileGreen", "live preview"
  elseif trimmed:match("^'<,'>") then
    return " : ", "CmdTileGreen", "Tab:complete"
  elseif trimmed:match("^!") then
    return " ! ", "CmdTileRed", "shell"
  elseif trimmed:match("^lua%f[%W]") or trimmed:match("^=") then
    return " : ", "CmdTileBlue", "Tab:complete"
  end

  return " : ", "CmdTilePeach", "Tab:complete"
end

local function compute_right_hint(hint_kind, raw_cmd)
  if hint_kind == "search" then
    if raw_cmd == "" then
      return ""
    end
    local ok, sc = pcall(fn.searchcount, { recompute = 1, maxcount = 999, pattern = raw_cmd })
    if ok and type(sc) == "table" and sc.total then
      if sc.incomplete == 1 then
        return "…/…"
      elseif sc.total == 0 then
        return "0 hits"
      end
      local tot = sc.total > 999 and "999+" or tostring(sc.total)
      return string.format("%d/%s", sc.current or 0, tot)
    end
    return ""
  elseif hint_kind == "expr" then
    return "expr"
  end
  return hint_kind or ""
end

local function source_cursor_badge()
  local w = api.nvim_win_is_valid(state.source_win) and state.source_win or api.nvim_get_current_win()
  local ok, cur = pcall(api.nvim_win_get_cursor, w)
  if not ok or not cur then
    return " 1:1 "
  end
  return string.format(" %d:%d ", cur[1], cur[2] + 1)
end

local function ensure_win()
  local curtab = api.nvim_get_current_tabpage()
  if not api.nvim_buf_is_valid(state.buf) then
    state.buf = api.nvim_create_buf(false, true)
    vim.bo[state.buf].buftype = "nofile"
    vim.bo[state.buf].bufhidden = "hide"
    vim.bo[state.buf].swapfile = false
    vim.bo[state.buf].modifiable = true
    vim.bo[state.buf].undolevels = -1
  end

  local width, height, row, col = rail_geometry(1)
  if not api.nvim_win_is_valid(state.win) then
    vim._with({ silent = true, noautocmd = true }, function()
      state.win = api.nvim_open_win(state.buf, false, {
        relative = "editor",
        row = row,
        col = col,
        width = width,
        height = height,
        style = "minimal",
        border = "none",
        focusable = false,
        zindex = 220,
        hide = true,
        noautocmd = true,
        _cmdline_offset = 4,
      })
    end)
    vim._with({ win = state.win, noautocmd = true }, function()
      api.nvim_set_option_value("eventignorewin", "all", { scope = "local" })
      api.nvim_set_option_value("wrap", true, { scope = "local" })
      api.nvim_set_option_value("linebreak", false, { scope = "local" })
      api.nvim_set_option_value("foldenable", false, { scope = "local" })
      api.nvim_set_option_value("spell", false, { scope = "local" })
      api.nvim_set_option_value(
        "winhighlight",
        "Normal:CmdRailBg,NormalFloat:CmdRailBg,Search:,CurSearch:,IncSearch:",
        { scope = "local" }
      )
    end)
  elseif api.nvim_win_get_tabpage(state.win) ~= curtab then
    pcall(api.nvim_win_close, state.win, true)
    state.win = -1
    ensure_win()
  end
end

local function highlight_vim_cmdline(row_idx, prefix_bytes, raw_cmd)
  if raw_cmd == "" then
    return
  end
  local src = ":" .. raw_cmd
  local ok, parser = pcall(vim.treesitter.get_string_parser, src, "vim")
  if not ok or not parser then
    return
  end
  pcall(function()
    parser:parse(true)
    parser:for_each_tree(function(tstree, tree)
      local query = tstree and vim.treesitter.query.get(tree:lang(), "highlights")
      if not query then
        return
      end
      for capture, node in query:iter_captures(tstree:root(), src) do
        local _, sc, _, ec = node:range()
        local name = query.captures[capture]
        if name and name:sub(1, 1) ~= "_" and ec > 1 then
          local adj_s = prefix_bytes + math.max(0, sc - 1)
          local adj_e = prefix_bytes + math.max(0, ec - 1)
          if adj_e > adj_s then
            pcall(api.nvim_buf_set_extmark, state.buf, hl_ns, row_idx, adj_s, {
              end_row = row_idx,
              end_col = adj_e,
              hl_group = "@" .. name .. ".vim",
              priority = 120,
            })
          end
        end
      end
    end)
  end)
end

local function flush_redraw(with_cursor)
  if state.redrawing then
    return
  end
  state.redrawing = true
  pcall(api.nvim__redraw, {
    flush = true,
    cursor = with_cursor and api.nvim_win_is_valid(state.win) or nil,
    win = with_cursor and api.nvim_win_is_valid(state.win) and state.win or nil,
  })
  state.redrawing = false
end

local function on_cmdline_show(content, pos, firstc, prompt, indent, level, _hl_id)
  if state.level == 0 then
    local cur_w = api.nvim_get_current_win()
    if cur_w ~= state.win then
      state.source_win = cur_w
    end
  end
  ensure_win()

  local raw = ""
  for _, chunk in ipairs(content or {}) do
    raw = raw .. (chunk[2] or "")
  end
  local trans_cmd = fn.strtrans(raw)
  local prompt_str = type(prompt) == "string" and prompt or ""

  local tile_text, tile_hl, hint_kind = classify_mode(firstc or "", prompt_str, raw)
  local pad_indent = string.rep(" ", indent or 0)
  local prompt_part = ""
  if prompt_str ~= "" then
    prompt_part = fn.strtrans(prompt_str) .. (prompt_str:match("%s$") and "" or " ")
  end
  local prefix = tile_text .. " " .. prompt_part .. pad_indent

  local lines = {}
  for _, bl in ipairs(state.block_lines) do
    lines[#lines + 1] = bl
  end
  state.srow = #lines
  local active_line = prefix .. trans_cmd .. " "
  lines[#lines + 1] = active_line
  state.erow = #lines - 1

  state.prefix_len = #prefix
  state.cmdbuff = raw
  state.firstc = firstc or ""
  state.level = level or 1

  api.nvim_buf_set_lines(state.buf, 0, -1, false, lines)
  api.nvim_buf_clear_namespace(state.buf, hl_ns, 0, -1)

  for r = 0, state.erow - 1 do
    api.nvim_buf_set_extmark(state.buf, hl_ns, r, 0, {
      end_row = r,
      end_col = #lines[r + 1],
      hl_group = "CmdRailBlock",
      priority = 110,
    })
  end

  -- Compact 3-cell flush-left square tile (`[ : ]`, `[ / ]`, `[ ? ]`, `[ = ]`)
  api.nvim_buf_set_extmark(state.buf, hl_ns, state.erow, 0, {
    end_row = state.erow,
    end_col = #tile_text,
    hl_group = tile_hl,
    priority = 170,
  })

  if prompt_part ~= "" then
    api.nvim_buf_set_extmark(state.buf, hl_ns, state.erow, #tile_text + 1, {
      end_row = state.erow,
      end_col = #tile_text + 1 + #prompt_part,
      hl_group = "CmdRailPrompt",
      priority = 160,
    })
  end

  if (firstc == ":" or (firstc == "" and prompt_str == "")) and trans_cmd == raw then
    highlight_vim_cmdline(state.erow, state.prefix_len, raw)
  elseif firstc == "/" or firstc == "?" then
    api.nvim_buf_set_extmark(state.buf, hl_ns, state.erow, state.prefix_len, {
      end_row = state.erow,
      end_col = state.prefix_len + #trans_cmd,
      hl_group = "String",
      priority = 120,
    })
  end

  local cols = vim.o.columns
  local line_dw = fn.strdisplaywidth(active_line)
  local wrapped_rows = math.max(1, math.ceil(math.max(1, line_dw) / math.max(10, cols)))
  local total_rows = (#lines - 1) + wrapped_rows
  local w, h, r, c = rail_geometry(total_rows)

  local pos_badge = source_cursor_badge()
  local hint_text = compute_right_hint(hint_kind, raw)
  local right_chunks = {}
  local right_w = fn.strdisplaywidth(pos_badge)
  if hint_text ~= "" and (line_dw + #hint_text + right_w + 4 <= cols) then
    right_chunks[#right_chunks + 1] = { " " .. hint_text .. "  ", "CmdRailHint" }
  end
  if line_dw + right_w + 2 <= cols then
    right_chunks[#right_chunks + 1] = { pos_badge, "CmdRailPos" }
  end
  if #right_chunks > 0 and wrapped_rows == 1 then
    api.nvim_buf_set_extmark(state.buf, hl_ns, state.erow, 0, {
      virt_text = right_chunks,
      virt_text_pos = "right_align",
      priority = 150,
    })
  end

  api.nvim_win_set_config(state.win, {
    relative = "editor",
    row = r,
    col = c,
    width = w,
    height = h,
    hide = false,
    _cmdline_offset = fn.strdisplaywidth(prefix),
  })

  local byte_pos = #fn.strtrans(raw:sub(1, pos or 0))
  pcall(api.nvim_win_set_cursor, state.win, { state.erow + 1, state.prefix_len + byte_pos })
  flush_redraw(true)
end

local function on_cmdline_pos(pos, _level)
  if not api.nvim_win_is_valid(state.win) then
    return
  end
  local byte_pos = #fn.strtrans(state.cmdbuff:sub(1, pos or 0))
  pcall(api.nvim_win_set_cursor, state.win, { state.erow + 1, state.prefix_len + byte_pos })
  flush_redraw(true)
end

local function on_cmdline_special_char(ch, shift, _level)
  if not api.nvim_win_is_valid(state.win) then
    return
  end
  api.nvim_win_call(state.win, function()
    pcall(api.nvim_put, { ch or "" }, shift and "" or "c", false, false)
  end)
  flush_redraw(true)
end

local function on_cmdline_hide(level, _abort)
  local min_lvl = fn.getcmdwintype() == "" and 1 or 2
  if #state.block_lines > 0 or (level and level > min_lvl) then
    return
  end
  state.level = 0
  state.cmdbuff = ""
  if api.nvim_win_is_valid(state.win) then
    api.nvim_win_set_config(state.win, { hide = true })
  end
  if api.nvim_buf_is_valid(state.buf) then
    api.nvim_buf_clear_namespace(state.buf, hl_ns, 0, -1)
    api.nvim_buf_set_lines(state.buf, 0, -1, false, { "" })
  end
  flush_redraw(false)
end

local function chunks_to_block_line(chunks)
  local s = ""
  for _, c in ipairs(chunks or {}) do
    s = s .. (c[2] or "")
  end
  return " : " .. fn.strtrans(s)
end

local function on_cmdline_block_show(lines)
  state.block_lines = {}
  for _, l in ipairs(lines or {}) do
    state.block_lines[#state.block_lines + 1] = chunks_to_block_line(l)
  end
end

local function on_cmdline_block_append(line)
  state.block_lines[#state.block_lines + 1] = chunks_to_block_line(line)
end

local function on_cmdline_block_hide()
  state.block_lines = {}
  on_cmdline_hide(1, true)
end

local handlers = {
  cmdline_show = on_cmdline_show,
  cmdline_pos = on_cmdline_pos,
  cmdline_special_char = on_cmdline_special_char,
  cmdline_hide = on_cmdline_hide,
  cmdline_block_show = on_cmdline_block_show,
  cmdline_block_append = on_cmdline_block_append,
  cmdline_block_hide = on_cmdline_block_hide,
}

local function attach()
  if state.attached or #api.nvim_list_uis() == 0 then
    return
  end
  state.attached = true

  vim.ui_attach(ui_ns, { ext_cmdline = true }, function(event, ...)
    local fn_handler = handlers[event]
    if not fn_handler then
      return
    end
    if vim.in_fast_event() then
      local args = { ... }
      vim.schedule(function()
        fn_handler(unpack(args))
      end)
    else
      fn_handler(...)
    end
  end)
end

function M.setup()
  M.apply_highlights()
  local aug = api.nvim_create_augroup("core_cmdline", { clear = true })

  api.nvim_create_autocmd("ColorScheme", {
    group = aug,
    callback = M.apply_highlights,
  })

  api.nvim_create_autocmd("VimResized", {
    group = aug,
    callback = function()
      if state.level > 0 and api.nvim_win_is_valid(state.win) then
        local cfg = api.nvim_win_get_config(state.win)
        local w, h, r, c = rail_geometry(cfg.height or 1)
        api.nvim_win_set_config(state.win, {
          relative = "editor",
          row = r,
          col = c,
          width = w,
          height = h,
        })
      end
    end,
  })

  if #api.nvim_list_uis() > 0 then
    attach()
  else
    api.nvim_create_autocmd("UIEnter", {
      group = aug,
      once = true,
      callback = attach,
    })
  end
end

return M
