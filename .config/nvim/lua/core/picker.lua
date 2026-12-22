-- =============================================================================
-- Native 1:V3 Compact Spotlight Picker with On-Demand `Tab` Preview Drawer
-- =============================================================================
-- Design 1:V3:
--   - Compact single-column centered card by default (no permanent preview clutter)
--   - Single unified #11111b top input bar: `[ FILES ]  query█    Tab:preview · 3/48`
--   - Solid #181825 list body, #313244 selection row with #a6e3a1 `▌` bar
--   - Press `Tab` anytime to toggle the right-hand #11111b Treesitter preview drawer

local M = {}

local icons = require("core.icons")
local theme = require("core.theme")
local ns = vim.api.nvim_create_namespace("core_picker")
local active_state = nil

function M.apply_highlights()
  local c = theme.palette
  local hl = function(name, val)
    vim.api.nvim_set_hl(0, name, val)
  end
  hl("PickerHeaderBg", { fg = c.text, bg = c.surface0 })
  hl("PickerPreviewHeaderBg", { fg = c.text, bg = c.cursorline })
  hl("PickerInputBg", { fg = c.text, bg = c.crust, bold = true })
  hl("PickerListBg", { fg = c.text, bg = c.mantle })
  hl("PickerPreviewBg", { fg = c.text, bg = c.crust })
  hl("PickerRowSel", { bg = c.surface0, bold = true })
  hl("PickerPreviewLine", { bg = c.surface0 })
  hl("PickerBarGreen", { fg = c.green, bold = true })
  hl("PickerMatch", { fg = c.blue, bold = true })
  hl("PickerMuted", { fg = c.overlay0 })
  hl("PickerSub", { fg = c.overlay2 })
  hl("PickerGhost", { fg = c.surface2 })
  local bfg = c.badge_fg or c.crust
  hl("PickerBadgeBlue", { fg = bfg, bg = c.blue, bold = true })
  hl("PickerBadgeGreen", { fg = bfg, bg = c.green, bold = true })
  hl("PickerBadgeMauve", { fg = bfg, bg = c.mauve, bold = true })
  hl("PickerBadgeYellow", { fg = bfg, bg = c.yellow, bold = true })
  hl("PickerBadgeRed", { fg = bfg, bg = c.red, bold = true })
  hl("PickerBadgeTeal", { fg = bfg, bg = c.teal, bold = true })
  hl("PickerBadgePeach", { fg = bfg, bg = c.peach, bold = true })
end

local function create_scratch_buf()
  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].swapfile = false
  vim.bo[buf].undolevels = -1
  return buf
end

local function close_picker()
  local st = active_state
  if not st then
    return
  end
  active_state = nil

  if st.job then
    pcall(function() st.job:kill(9) end)
    st.job = nil
  end
  if st.timer then
    pcall(function()
      st.timer:stop()
      st.timer:close()
    end)
    st.timer = nil
  end

  if package.loaded["core.image"] then
    package.loaded["core.image"].clear_preview()
  end
  vim.cmd("stopinsert")
  for _, win in ipairs({ st.input_win, st.list_win, st.prev_hdr_win, st.prev_win }) do
    if win and vim.api.nvim_win_is_valid(win) then
      pcall(vim.api.nvim_win_close, win, true)
    end
  end
  for _, buf in ipairs({ st.input_buf, st.list_buf, st.prev_hdr_buf, st.prev_buf }) do
    if buf and vim.api.nvim_buf_is_valid(buf) then
      pcall(vim.api.nvim_buf_delete, buf, { force = true })
    end
  end
  if st.origin_win and vim.api.nvim_win_is_valid(st.origin_win) then
    pcall(vim.api.nvim_set_current_win, st.origin_win)
  end
end

local function compute_geometry(show_preview, can_preview)
  local cols = vim.o.columns
  local lines = vim.o.lines - vim.o.cmdheight
  local H = math.min(26, math.max(10, math.floor(lines * 0.58)))
  if show_preview and can_preview and cols >= 84 then
    local W = math.min(164, math.max(82, math.floor(cols * 0.82)))
    local LW = math.max(38, math.floor(W * 0.45))
    local RW = W - LW
    local row = math.max(1, math.floor((lines - H) / 2))
    local col = math.max(0, math.floor((cols - W) / 2))
    return { row = row, col = col, H = H, LW = LW, RW = RW, preview = true }
  end
  local LW = math.min(86, math.max(44, math.floor(cols * 0.46)))
  local row = math.max(2, math.floor((lines - H) * 0.38))
  local col = math.max(0, math.floor((cols - LW) / 2))
  return { row = row, col = col, H = H, LW = LW, RW = 0, preview = false }
end

local function update_prompt_decorations(st)
  if not vim.api.nvim_buf_is_valid(st.input_buf) then
    return
  end
  vim.api.nvim_buf_clear_namespace(st.input_buf, ns, 0, -1)

  -- V3 Unified single-line top bar: `[ TITLE ]  <query>     Tab:preview · N/M`
  vim.api.nvim_buf_set_extmark(st.input_buf, ns, 0, 0, {
    virt_text = {
      { " " .. st.title .. " ", st.badge_hl or "PickerBadgeBlue" },
      { "  ", "PickerInputBg" },
    },
    virt_text_pos = "inline",
    right_gravity = false,
  })

  local query = (vim.api.nvim_buf_get_lines(st.input_buf, 0, 1, false)[1] or "")
  if query == "" and st.placeholder then
    vim.api.nvim_buf_set_extmark(st.input_buf, ns, 0, 0, {
      virt_text = { { st.placeholder, "PickerGhost" } },
      virt_text_pos = "inline",
      right_gravity = true,
    })
  end

  local right_parts = {}
  if st.subtitle and st.subtitle ~= "" then
    right_parts[#right_parts + 1] = st.subtitle
  end
  if st.can_preview then
    right_parts[#right_parts + 1] = "Tab:preview"
  end
  right_parts[#right_parts + 1] = string.format("%d/%d", #st.filtered, #st.items)

  vim.api.nvim_buf_set_extmark(st.input_buf, ns, 0, 0, {
    virt_text = { { table.concat(right_parts, " · ") .. "  ", "PickerMuted" } },
    virt_text_pos = "right_align",
  })
end

local function update_preview(st)
  if not st.show_preview or not st.prev_win or not vim.api.nvim_win_is_valid(st.prev_win) then
    return
  end
  local item = st.filtered[st.sel]
  vim.bo[st.prev_hdr_buf].modifiable = true
  vim.api.nvim_buf_clear_namespace(st.prev_hdr_buf, ns, 0, -1)

  if not item then
    vim.api.nvim_buf_set_lines(st.prev_hdr_buf, 0, -1, false, { " PREVIEW " })
    vim.bo[st.prev_hdr_buf].modifiable = false
    vim.api.nvim_buf_set_extmark(st.prev_hdr_buf, ns, 0, 0, { end_col = 9, hl_group = "PickerBadgeTeal" })
    vim.bo[st.prev_buf].modifiable = true
    vim.api.nvim_buf_set_lines(st.prev_buf, 0, -1, false, { "" })
    vim.bo[st.prev_buf].modifiable = false
    return
  end

  local rel_label = item.rel or (item.file and vim.fn.fnamemodify(item.file, ":~:.")) or item.display or ""
  local loc_suffix = item.lnum and (":" .. item.lnum) or ""
  vim.api.nvim_buf_set_lines(st.prev_hdr_buf, 0, -1, false, { " PREVIEW   " .. rel_label .. loc_suffix })
  vim.bo[st.prev_hdr_buf].modifiable = false
  vim.api.nvim_buf_set_extmark(st.prev_hdr_buf, ns, 0, 0, { end_col = 9, hl_group = "PickerBadgeTeal" })

  if item.preview_lines then
    vim.treesitter.stop(st.prev_buf)
    vim.bo[st.prev_buf].modifiable = true
    vim.api.nvim_buf_set_lines(st.prev_buf, 0, -1, false, item.preview_lines)
    vim.bo[st.prev_buf].modifiable = false
    pcall(vim.api.nvim_win_set_cursor, st.prev_win, { 1, 0 })
    return
  end

  local fpath = item.file
  if not fpath or fpath == "" then
    return
  end

  local target_lnum = item.lnum or 1
  local img_mod = package.loaded["core.image"]
  if img_mod and img_mod.is_image(fpath) then
    st.last_preview_file = fpath
    img_mod.render_preview(st.prev_buf, st.prev_win, fpath)
    return
  end

  if img_mod then
    img_mod.clear_preview()
  end
  vim.wo[st.prev_win].number = true

  if st.last_preview_file ~= fpath then
    st.last_preview_file = fpath
    vim.treesitter.stop(st.prev_buf)
    local stat = vim.uv.fs_stat(fpath)
    local lines
    if not stat or stat.type ~= "file" then
      lines = { "  [Not a regular file]" }
    elseif stat.size > 1024 * 1024 then
      lines = { "  [File larger than 1 MB]" }
    else
      local fd = vim.uv.fs_open(fpath, "r", 438)
      if not fd then
        lines = { "  [Unable to read file]" }
      else
        local chunk = vim.uv.fs_read(fd, math.min(stat.size, 96 * 1024), 0) or ""
        vim.uv.fs_close(fd)
        lines = chunk:find("\0", 1, true) and { "  [Binary file]" } or vim.split(chunk, "\r?\n", { plain = false })
      end
    end

    vim.bo[st.prev_buf].modifiable = true
    vim.api.nvim_buf_set_lines(st.prev_buf, 0, -1, false, lines)
    vim.bo[st.prev_buf].modifiable = false

    local ft = vim.filetype.match({ filename = fpath })
    if ft and ft ~= "" then
      local lang = vim.treesitter.language.get_lang(ft) or ft
      pcall(vim.treesitter.start, st.prev_buf, lang)
    end
  end

  local total = vim.api.nvim_buf_line_count(st.prev_buf)
  local clamped = math.max(1, math.min(target_lnum, total))
  vim.wo[st.prev_win].cursorline = (item.lnum ~= nil)
  pcall(vim.api.nvim_win_set_cursor, st.prev_win, { clamped, 0 })
  vim.api.nvim_win_call(st.prev_win, function()
    vim.cmd("normal! zz")
  end)
end

local function toggle_preview_drawer(st)
  if not st.can_preview then
    return
  end
  st.show_preview = not st.show_preview
  local g = compute_geometry(st.show_preview, st.can_preview)
  st.show_preview = g.preview

  local base = { style = "minimal", relative = "editor", border = "none", zindex = 150 }
  vim.api.nvim_win_set_config(st.input_win, vim.tbl_extend("force", base, {
    row = g.row, col = g.col, width = g.LW, height = 1,
  }))
  vim.api.nvim_win_set_config(st.list_win, vim.tbl_extend("force", base, {
    row = g.row + 1, col = g.col, width = g.LW, height = g.H - 1,
  }))

  if st.show_preview then
    if not st.prev_hdr_buf or not vim.api.nvim_buf_is_valid(st.prev_hdr_buf) then
      st.prev_hdr_buf = create_scratch_buf()
      st.prev_buf = create_scratch_buf()
    end
    st.last_preview_file = nil
    st.prev_hdr_win = vim.api.nvim_open_win(st.prev_hdr_buf, false, vim.tbl_extend("force", base, {
      row = g.row, col = g.col + g.LW, width = g.RW, height = 1, focusable = false,
    }))
    vim.wo[st.prev_hdr_win].winhl = "Normal:PickerPreviewHeaderBg"

    st.prev_win = vim.api.nvim_open_win(st.prev_buf, false, vim.tbl_extend("force", base, {
      row = g.row + 1, col = g.col + g.LW, width = g.RW, height = g.H - 1, focusable = false,
    }))
    vim.wo[st.prev_win].winhl = "Normal:PickerPreviewBg,CursorLine:PickerPreviewLine"
    vim.wo[st.prev_win].number = true
    vim.wo[st.prev_win].relativenumber = false
    vim.wo[st.prev_win].signcolumn = "no"
    vim.wo[st.prev_win].wrap = false
    update_preview(st)
  else
    if package.loaded["core.image"] then
      package.loaded["core.image"].clear_preview()
    end
    for _, w in ipairs({ st.prev_hdr_win, st.prev_win }) do
      if w and vim.api.nvim_win_is_valid(w) then
        pcall(vim.api.nvim_win_close, w, true)
      end
    end
    st.prev_hdr_win, st.prev_win = nil, nil
  end
  update_prompt_decorations(st)
end

local function render_list(st)
  if not vim.api.nvim_buf_is_valid(st.list_buf) or not vim.api.nvim_win_is_valid(st.list_win) then
    return
  end

  local total = #st.filtered
  st.sel = total == 0 and 0 or math.max(1, math.min(st.sel, total))

  local h = vim.api.nvim_win_get_height(st.list_win)
  if st.sel == 0 then
    st.scroll = 1
  elseif st.sel < st.scroll then
    st.scroll = st.sel
  elseif st.sel >= st.scroll + h then
    st.scroll = st.sel - h + 1
  end

  local lines, marks = {}, {}
  if total == 0 then
    lines[1] = "   No matches"
    marks[1] = { empty = true }
  else
    local last = math.min(total, st.scroll + h - 1)
    for idx = st.scroll, last do
      local it = st.filtered[idx]
      local is_sel = (idx == st.sel)
      local bar = is_sel and "▌ " or "  "
      if not it.icon then
        if it.file then
          it.icon, it.icon_hl = icons.file(it.file)
        else
          it.icon, it.icon_hl = "• ", "PickerSub"
        end
      end
      local prefix = bar .. " " .. it.icon
      local title = it.display or it.text or ""
      lines[#lines + 1] = prefix .. title
      marks[#marks + 1] = {
        is_sel = is_sel,
        bar_end = #bar,
        ic_start = #bar + 1,
        ic_end = #prefix,
        title_start = #prefix,
        icon_hl = it.icon_hl,
        meta = it.meta,
        positions = it._match_pos,
      }
    end
  end

  vim.bo[st.list_buf].modifiable = true
  vim.api.nvim_buf_set_lines(st.list_buf, 0, -1, false, lines)
  vim.bo[st.list_buf].modifiable = false

  vim.api.nvim_buf_clear_namespace(st.list_buf, ns, 0, -1)
  for row_i, m in ipairs(marks) do
    local l0 = row_i - 1
    if m.empty then
      vim.api.nvim_buf_set_extmark(st.list_buf, ns, l0, 0, {
        end_col = #lines[row_i],
        hl_group = "PickerMuted",
      })
    else
      if m.is_sel then
        vim.api.nvim_buf_set_extmark(st.list_buf, ns, l0, 0, {
          line_hl_group = "PickerRowSel",
          priority = 90,
        })
        vim.api.nvim_buf_set_extmark(st.list_buf, ns, l0, 0, {
          end_col = m.bar_end,
          hl_group = "PickerBarGreen",
          priority = 120,
        })
      end
      if m.icon_hl then
        vim.api.nvim_buf_set_extmark(st.list_buf, ns, l0, m.ic_start, {
          end_col = m.ic_end,
          hl_group = m.icon_hl,
          priority = 110,
        })
      end
      if m.positions then
        local line_len = #lines[row_i]
        for _, byte_idx in ipairs(m.positions) do
          local c0 = m.title_start + byte_idx
          if c0 >= m.title_start and c0 < line_len then
            pcall(vim.api.nvim_buf_set_extmark, st.list_buf, ns, l0, c0, {
              end_col = math.min(line_len, c0 + 1),
              hl_group = "PickerMatch",
              priority = 130,
            })
          end
        end
      end
      if m.meta and m.meta ~= "" then
        vim.api.nvim_buf_set_extmark(st.list_buf, ns, l0, 0, {
          virt_text = { { "  " .. m.meta .. "  ", m.is_sel and "PickerSub" or "PickerGhost" } },
          virt_text_pos = "right_align",
          priority = 100,
        })
      end
    end
  end

  update_prompt_decorations(st)
  update_preview(st)
end

local function apply_filter(st, query)
  st.query = query
  if st.live_fn then
    return
  end
  if not query or vim.trim(query) == "" then
    for _, it in ipairs(st.items) do
      it._match_pos = nil
    end
    st.filtered = st.items
  else
    local res = vim.fn.matchfuzzypos(st.items, vim.trim(query), { key = "search_key", limit = 400 })
    local matched = res[1] or {}
    local pos_list = res[2] or {}
    for i, it in ipairs(matched) do
      it._match_pos = it._direct_pos and pos_list[i] or nil
    end
    st.filtered = matched
  end
  st.sel = #st.filtered > 0 and 1 or 0
  st.scroll = 1
  render_list(st)
  if st.on_select and st.sel > 0 and st.filtered[st.sel] then
    st.on_select(st.filtered[st.sel])
  end
end

local function default_accept(item)
  if not item then
    return
  end
  if item.on_choice then
    item.on_choice(item)
    return
  end
  if item.bufnr and vim.api.nvim_buf_is_valid(item.bufnr) then
    vim.api.nvim_set_current_buf(item.bufnr)
  elseif item.file then
    vim.cmd("edit " .. vim.fn.fnameescape(item.file))
  end
  if item.lnum then
    local total = vim.api.nvim_buf_line_count(0)
    local ln = math.max(1, math.min(item.lnum, total))
    pcall(vim.api.nvim_win_set_cursor, 0, { ln, math.max(0, (item.col or 1) - 1) })
    vim.cmd("normal! zz")
  end
end

function M.open(opts)
  close_picker()
  M.apply_highlights()

  local can_preview = opts.preview ~= false
  local show_preview = opts.start_preview == true
  local g = compute_geometry(show_preview, can_preview)

  local input_buf = create_scratch_buf()
  local list_buf = create_scratch_buf()
  local base = { style = "minimal", relative = "editor", border = "none", zindex = 150 }

  local input_win = vim.api.nvim_open_win(input_buf, true, vim.tbl_extend("force", base, {
    row = g.row, col = g.col, width = g.LW, height = 1, focusable = true,
  }))
  vim.wo[input_win].winhl = "Normal:PickerInputBg"

  local list_win = vim.api.nvim_open_win(list_buf, false, vim.tbl_extend("force", base, {
    row = g.row + 1, col = g.col, width = g.LW, height = g.H - 1, focusable = false,
  }))
  vim.wo[list_win].winhl = "Normal:PickerListBg"

  local st = {
    origin_win = opts.origin_win or vim.fn.win_getid(vim.fn.winnr("#")),
    title = opts.title or "PICKER",
    subtitle = opts.subtitle,
    placeholder = opts.placeholder or "Filter…",
    badge_hl = opts.badge_hl or "PickerBadgeBlue",
    can_preview = can_preview,
    show_preview = false,
    input_buf = input_buf,
    list_buf = list_buf,
    input_win = input_win,
    list_win = list_win,
    items = opts.items or {},
    filtered = opts.items or {},
    sel = (#(opts.items or {}) > 0) and 1 or 0,
    scroll = 1,
    query = opts.initial_query or "",
    live_fn = opts.live_fn,
    on_accept = opts.on_accept or default_accept,
    on_select = opts.on_select,
    job = nil,
    timer = nil,
    last_preview_file = nil,
  }
  active_state = st

  if show_preview and can_preview then
    toggle_preview_drawer(st)
  end

  if st.query ~= "" then
    vim.api.nvim_buf_set_lines(input_buf, 0, -1, false, { st.query })
  end

  local function move(delta)
    local n = #st.filtered
    if n == 0 then
      return
    end
    st.sel = ((st.sel - 1 + delta) % n) + 1
    render_list(st)
    if opts.on_select and st.filtered[st.sel] then
      opts.on_select(st.filtered[st.sel])
    end
  end

  local function scroll_preview(delta)
    if st.show_preview and st.prev_win and vim.api.nvim_win_is_valid(st.prev_win) then
      vim.api.nvim_win_call(st.prev_win, function()
        local cur = vim.api.nvim_win_get_cursor(0)[1]
        local max_l = vim.api.nvim_buf_line_count(0)
        vim.api.nvim_win_set_cursor(0, { math.max(1, math.min(max_l, cur + delta)), 0 })
      end)
    end
  end

  local function accept()
    local chosen = st.filtered[st.sel]
    local cb = st.on_accept
    close_picker()
    if chosen then
      cb(chosen)
    elseif opts.on_cancel then
      opts.on_cancel()
    end
  end

  local function cancel()
    close_picker()
    if opts.on_cancel then
      opts.on_cancel()
    end
  end

  local km_opts = { buffer = input_buf, silent = true, nowait = true }
  vim.keymap.set({ "i", "n" }, "<Esc>", cancel, km_opts)
  vim.keymap.set({ "i", "n" }, "<C-c>", cancel, km_opts)
  vim.keymap.set("n", "q", cancel, km_opts)
  vim.keymap.set({ "i", "n" }, "<CR>", accept, km_opts)
  vim.keymap.set({ "i", "n" }, "<Down>", function() move(1) end, km_opts)
  vim.keymap.set({ "i", "n" }, "<Up>", function() move(-1) end, km_opts)
  vim.keymap.set({ "i", "n" }, "<C-j>", function() move(1) end, km_opts)
  vim.keymap.set({ "i", "n" }, "<C-k>", function() move(-1) end, km_opts)
  vim.keymap.set({ "i", "n" }, "<C-n>", function() move(1) end, km_opts)
  vim.keymap.set({ "i", "n" }, "<C-p>", function() move(-1) end, km_opts)
  for _, key in ipairs({ "<C-h>", "<C-l>", "<C-w>" }) do
    vim.keymap.set("n", key, "<Nop>", km_opts)
  end
  vim.keymap.set({ "i", "n" }, "<Tab>", function() toggle_preview_drawer(st) end, km_opts)
  vim.keymap.set({ "i", "n" }, "<C-d>", function()
    if opts.on_ctrl_d then
      opts.on_ctrl_d(st)
    else
      scroll_preview(10)
    end
  end, km_opts)
  vim.keymap.set({ "i", "n" }, "<C-u>", function()
    if st.show_preview then
      scroll_preview(-10)
    else
      vim.api.nvim_buf_set_lines(input_buf, 0, -1, false, { "" })
    end
  end, km_opts)

  if opts.extra_keys then
    for lhs, fn in pairs(opts.extra_keys) do
      vim.keymap.set({ "i", "n" }, lhs, function() fn(st) end, km_opts)
    end
  end

  vim.api.nvim_create_autocmd({ "TextChangedI", "TextChanged" }, {
    buffer = input_buf,
    callback = function()
      if active_state ~= st then
        return
      end
      local q = vim.api.nvim_buf_get_lines(input_buf, 0, 1, false)[1] or ""
      if st.live_fn then
        st.live_fn(st, q)
      else
        apply_filter(st, q)
      end
    end,
  })

  vim.api.nvim_create_autocmd("WinLeave", {
    buffer = input_buf,
    once = true,
    callback = function()
      vim.schedule(function()
        if active_state == st then
          cancel()
        end
      end)
    end,
  })

  if st.live_fn then
    render_list(st)
    st.live_fn(st, st.query)
  else
    apply_filter(st, st.query)
  end

  vim.cmd("startinsert!")
  return st
end

function M.set_items(st, items)
  if active_state ~= st then
    return
  end
  st.items = items
  if st.live_fn then
    st.filtered = items
    st.sel = #items > 0 and 1 or 0
    st.scroll = 1
    render_list(st)
  else
    apply_filter(st, st.query)
  end
end

-- =============================================================================
-- Built-in Sources
-- =============================================================================

function M.files(opts)
  opts = opts or {}
  local cwd = opts.cwd or vim.uv.cwd()
  local show_hidden = opts.hidden ~= false
  local origin_win = vim.api.nvim_get_current_win()

  local function load_fd(st)
    if st.job then
      pcall(function() st.job:kill(9) end)
    end
    st.subtitle = show_hidden and ".*" or nil
    local cmd = { "fd", "--type", "f", "--color", "never", "--exclude", ".git", "--exclude", ".DS_Store", "--exclude", "node_modules" }
    if show_hidden then
      cmd[#cmd + 1] = "--hidden"
    end
    st.job = vim.system(cmd, { cwd = cwd, text = true }, function(out)
      vim.schedule(function()
        if active_state ~= st then
          return
        end
        local items = {}
        for line in (out.stdout or ""):gmatch("[^\r\n]+") do
          local base = vim.fs.basename(line)
          local dir = vim.fs.dirname(line)
          items[#items + 1] = {
            file = cwd .. "/" .. line,
            rel = line,
            display = base,
            meta = (dir ~= "." and (dir .. "/") or "./"),
            search_key = line,
            _direct_pos = (dir == "."),
          }
        end
        M.set_items(st, items)
      end)
    end)
  end

  local st = M.open({
    origin_win = origin_win,
    title = "FILES",
    badge_hl = "PickerBadgeBlue",
    placeholder = "Search files…",
    items = {},
    extra_keys = {
      ["<A-h>"] = function(s)
        show_hidden = not show_hidden
        load_fd(s)
      end,
      ["<C-o>"] = function(s)
        show_hidden = not show_hidden
        load_fd(s)
      end,
    },
  })
  load_fd(st)
end

function M.grep(opts)
  opts = opts or {}
  local cwd = opts.cwd or vim.uv.cwd()
  local origin_win = vim.api.nvim_get_current_win()

  local function run_rg(st, query)
    st.query = query
    if st.job then
      pcall(function() st.job:kill(9) end)
      st.job = nil
    end
    if st.timer then
      st.timer:stop()
    else
      st.timer = vim.uv.new_timer()
    end

    local q = vim.trim(query or "")
    if #q < 2 then
      M.set_items(st, {})
      return
    end

    st.timer:start(35, 0, function()
      vim.schedule(function()
        if active_state ~= st then
          return
        end
        local cmd = {
          "rg", "--vimgrep", "--smart-case", "--color", "never",
          "--hidden", "--max-columns", "240", "--max-count", "80",
          "-g", "!.git", "-g", "!.DS_Store", "-g", "!node_modules",
          "--", q,
        }
        st.job = vim.system(cmd, { cwd = cwd, text = true }, function(out)
          vim.schedule(function()
            if active_state ~= st then
              return
            end
            local items = {}
            local count = 0
            for line in (out.stdout or ""):gmatch("[^\r\n]+") do
              local f, lnum, col_s, txt = line:match("^(.+):(%d+):(%d+):(.*)$")
              if f and lnum then
                count = count + 1
                local snippet = vim.trim(txt):sub(1, 64)
                local base = vim.fs.basename(f)
                items[#items + 1] = {
                  file = cwd .. "/" .. f,
                  rel = f,
                  lnum = tonumber(lnum),
                  col = tonumber(col_s),
                  display = snippet,
                  meta = string.format("%s:%s", base, lnum),
                  search_key = line,
                }
                if count >= 400 then
                  break
                end
              end
            end
            M.set_items(st, items)
          end)
        end)
      end)
    end)
  end

  M.open({
    origin_win = origin_win,
    title = "GREP",
    badge_hl = "PickerBadgeGreen",
    placeholder = "Live ripgrep…",
    initial_query = opts.search or "",
    live_fn = run_rg,
  })
end

function M.grep_word()
  local m = vim.fn.mode()
  local word
  if m == "v" or m == "V" or m == "\22" then
    local reg = vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos("."), { type = m })
    word = vim.trim((reg[1] or ""):gsub("\r?\n", " "))
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "nx", false)
  end
  if not word or word == "" then
    word = vim.fn.expand("<cword>")
  end
  M.grep({ search = word })
end

function M.buffers()
  local origin_win = vim.api.nvim_get_current_win()
  local cur_buf = vim.api.nvim_get_current_buf()

  local function collect()
    local infos = vim.fn.getbufinfo({ buflisted = 1 })
    table.sort(infos, function(a, b)
      if (a.bufnr == cur_buf) ~= (b.bufnr == cur_buf) then
        return b.bufnr == cur_buf
      end
      return (a.lastused or 0) > (b.lastused or 0)
    end)
    local items = {}
    for _, b in ipairs(infos) do
      local name = b.name ~= "" and vim.fn.fnamemodify(b.name, ":~:.") or "[No Name]"
      local base = b.name ~= "" and vim.fs.basename(b.name) or "[No Name]"
      local dir = b.name ~= "" and vim.fn.fnamemodify(name, ":h") or ""
      local flag = (b.changed == 1 and "● " or "") .. (b.bufnr == cur_buf and "cur" or ("#" .. b.bufnr))
      items[#items + 1] = {
        bufnr = b.bufnr,
        file = b.name ~= "" and b.name or nil,
        rel = name,
        lnum = b.lnum,
        display = base,
        meta = (dir ~= "." and dir ~= "" and (dir .. "/ · ") or "") .. flag,
        search_key = name,
        _direct_pos = (dir == "." or dir == ""),
      }
    end
    return items
  end

  M.open({
    origin_win = origin_win,
    title = "BUFFERS",
    badge_hl = "PickerBadgeMauve",
    placeholder = "Switch buffer (^d close)…",
    items = collect(),
    on_ctrl_d = function(st)
      local it = st.filtered[st.sel]
      if it and it.bufnr and vim.api.nvim_buf_is_valid(it.bufnr) then
        pcall(vim.api.nvim_buf_delete, it.bufnr, { force = false })
        M.set_items(st, collect())
      end
    end,
  })
end

function M.recent()
  local origin_win = vim.api.nvim_get_current_win()
  local items, seen = {}, {}
  for _, f in ipairs(vim.v.oldfiles or {}) do
    local real = vim.uv.fs_realpath(f) or f
    if not seen[real] and vim.uv.fs_stat(real) then
      seen[real] = true
      local rel = vim.fn.fnamemodify(real, ":~:.")
      local base = vim.fs.basename(real)
      local dir = vim.fn.fnamemodify(rel, ":h")
      items[#items + 1] = {
        file = real,
        rel = rel,
        display = base,
        meta = dir ~= "." and (dir .. "/") or "./",
        search_key = rel,
      }
    end
  end
  M.open({
    origin_win = origin_win,
    title = "RECENT",
    badge_hl = "PickerBadgePeach",
    placeholder = "Recent files…",
    items = items,
  })
end

function M.diagnostics(opts)
  opts = opts or {}
  local origin_win = vim.api.nvim_get_current_win()
  local filter_buf = opts.bufnr == 0 and vim.api.nvim_get_current_buf() or opts.bufnr
  local sev_icon = {
    [vim.diagnostic.severity.ERROR] = { " ", "DiagnosticError" },
    [vim.diagnostic.severity.WARN] = { " ", "DiagnosticWarn" },
    [vim.diagnostic.severity.INFO] = { " ", "DiagnosticInfo" },
    [vim.diagnostic.severity.HINT] = { " ", "DiagnosticHint" },
  }
  local items = {}
  for _, d in ipairs(vim.diagnostic.get(filter_buf)) do
    local name = vim.api.nvim_buf_get_name(d.bufnr)
    local ic = sev_icon[d.severity] or { "• ", "PickerSub" }
    local msg = (d.message or ""):gsub("\r?\n", " ")
    local base = name ~= "" and vim.fs.basename(name) or ("[buf " .. d.bufnr .. "]")
    items[#items + 1] = {
      bufnr = d.bufnr,
      file = name ~= "" and name or nil,
      lnum = d.lnum + 1,
      col = d.col + 1,
      icon = ic[1],
      icon_hl = ic[2],
      display = msg,
      meta = string.format("%s:%d", base, d.lnum + 1),
      search_key = base .. " " .. msg,
    }
  end
  M.open({
    origin_win = origin_win,
    title = "DIAG",
    badge_hl = "PickerBadgeRed",
    placeholder = "Filter diagnostics…",
    items = items,
  })
end

function M.lsp_symbols()
  local origin_win = vim.api.nvim_get_current_win()
  local buf = vim.api.nvim_get_current_buf()
  local fname = vim.api.nvim_buf_get_name(buf)
  local clients = vim.lsp.get_clients({ bufnr = buf, method = "textDocument/documentSymbol" })
  if #clients == 0 then
    vim.notify("No LSP documentSymbol provider", vim.log.levels.INFO)
    return
  end
  local params = { textDocument = vim.lsp.util.make_text_document_params(buf) }
  vim.lsp.buf_request_all(buf, "textDocument/documentSymbol", params, function(results)
    local items = {}
    local kinds = vim.lsp.protocol.SymbolKind
    local function walk(list, prefix)
      for _, sym in ipairs(list or {}) do
        local range = (sym.selectionRange or sym.range or (sym.location and sym.location.range))
        local kname = kinds[sym.kind] or "Symbol"
        local kinfo = icons.kinds[kname]
        local full = prefix ~= "" and (prefix .. "." .. sym.name) or sym.name
        if range then
          items[#items + 1] = {
            bufnr = buf,
            file = fname,
            lnum = range.start.line + 1,
            col = range.start.character + 1,
            icon = (kinfo and kinfo[1] or "ƒ") .. " ",
            icon_hl = "PickerMatch",
            display = full,
            meta = string.format("%s · :%d", kinfo and kinfo[2] or kname, range.start.line + 1),
            search_key = full .. " " .. kname,
            _direct_pos = true,
          }
        end
        if sym.children then
          walk(sym.children, full)
        end
      end
    end
    for _, res in pairs(results or {}) do
      if res.result then
        walk(res.result, "")
      end
    end
    vim.schedule(function()
      M.open({
        origin_win = origin_win,
        title = "SYMBOLS",
        badge_hl = "PickerBadgeYellow",
        placeholder = "Document symbols…",
        items = items,
      })
    end)
  end)
end

function M.lsp_locations(method, title)
  local origin_win = vim.api.nvim_get_current_win()
  local buf = vim.api.nvim_get_current_buf()
  local clients = vim.lsp.get_clients({ bufnr = buf, method = method })
  if #clients == 0 then
    return
  end
  ---@type table<string, any>
  local params = vim.lsp.util.make_position_params(origin_win, clients[1].offset_encoding)
  if method == "textDocument/references" then
    params.context = { includeDeclaration = true }
  end
  vim.lsp.buf_request_all(buf, method, params, function(results)
    local locs = {}
    for _, res in pairs(results or {}) do
      if res.result then
        local list = vim.islist(res.result) and res.result or { res.result }
        for _, it in ipairs(list) do
          local uri = it.uri or it.targetUri
          local range = it.targetSelectionRange or it.targetRange or it.range
          if uri and range then
            locs[#locs + 1] = { file = vim.uri.to_fname(uri), lnum = range.start.line + 1, col = range.start.character + 1 }
          end
        end
      end
    end
    vim.schedule(function()
      if #locs == 0 then
        vim.notify("No " .. title:lower() .. " found", vim.log.levels.INFO)
      elseif #locs == 1 then
        default_accept(locs[1])
      else
        local items = {}
        for _, l in ipairs(locs) do
          local rel = vim.fn.fnamemodify(l.file, ":~:.")
          items[#items + 1] = {
            file = l.file,
            rel = rel,
            lnum = l.lnum,
            col = l.col,
            display = vim.fs.basename(l.file),
            meta = string.format("%s:%d", rel, l.lnum),
            search_key = rel .. ":" .. l.lnum,
          }
        end
        M.open({
          origin_win = origin_win,
          title = title,
          badge_hl = "PickerBadgeBlue",
          items = items,
        })
      end
    end)
  end)
end

function M.keymaps()
  local origin_win = vim.api.nvim_get_current_win()
  local origin_buf = vim.api.nvim_win_get_buf(origin_win)
  local items, seen = {}, {}

  local function add_km(mode, km, is_buf)
    if not km.desc or km.desc == "" then
      return
    end
    local key = mode .. ":" .. km.lhs
    if seen[key] then
      return
    end
    seen[key] = true
    local lhs_disp = km.lhs:gsub("^ ", "<Space>")
    items[#items + 1] = {
      icon = "[" .. mode .. "] ",
      icon_hl = is_buf and "IconGreen" or "PickerMatch",
      display = km.desc,
      meta = lhs_disp,
      search_key = km.desc .. " " .. lhs_disp .. " " .. km.lhs,
      _direct_pos = true,
      on_choice = function()
        if vim.api.nvim_win_is_valid(origin_win) then
          pcall(vim.api.nvim_set_current_win, origin_win)
        end
        if mode == "n" then
          if type(km.callback) == "function" then
            km.callback()
          elseif km.rhs and km.rhs ~= "" then
            local tc = vim.api.nvim_replace_termcodes(km.rhs, true, false, true)
            vim.api.nvim_feedkeys(tc, km.noremap == 1 and "n" or "m", false)
          end
        end
      end,
    }
  end

  for _, mode in ipairs({ "n", "x", "i", "c" }) do
    for _, km in ipairs(vim.api.nvim_buf_get_keymap(origin_buf, mode)) do
      add_km(mode, km, true)
    end
    for _, km in ipairs(vim.api.nvim_get_keymap(mode)) do
      add_km(mode, km, false)
    end
  end

  M.open({
    origin_win = origin_win,
    title = "KEYS",
    badge_hl = "PickerBadgeTeal",
    preview = false,
    placeholder = "Search & run keymaps…",
    items = items,
  })
end

function M.commands()
  local origin_win = vim.api.nvim_get_current_win()
  local items = {}
  for _, cmd in ipairs(vim.fn.getcompletion("", "command")) do
    items[#items + 1] = {
      icon = ": ",
      icon_hl = "IconPeach",
      display = cmd,
      search_key = cmd,
      _direct_pos = true,
      on_choice = function()
        if vim.api.nvim_win_is_valid(origin_win) then
          pcall(vim.api.nvim_set_current_win, origin_win)
        end
        local ok, info = pcall(vim.api.nvim_get_commands, {})
        local def = ok and info and info[cmd] or nil
        if def and def.nargs ~= "0" then
          vim.api.nvim_feedkeys(":" .. cmd .. " ", "n", false)
        else
          pcall(function() vim.cmd(cmd) end)
        end
      end,
    }
  end
  M.open({
    origin_win = origin_win,
    title = "COMMANDS",
    badge_hl = "PickerBadgePeach",
    preview = false,
    placeholder = "Search & execute :commands…",
    items = items,
  })
end

function M.help()
  local origin_win = vim.api.nvim_get_current_win()
  local items = {}
  for _, t in ipairs(vim.fn.getcompletion("", "help")) do
    items[#items + 1] = {
      icon = "? ",
      icon_hl = "PickerSub",
      display = t,
      search_key = t,
      _direct_pos = true,
      on_choice = function()
        vim.cmd("help " .. t)
      end,
    }
  end
  M.open({
    origin_win = origin_win,
    title = "HELP",
    badge_hl = "PickerBadgeTeal",
    preview = false,
    placeholder = "Search :help…",
    items = items,
  })
end

function M.setup()
  M.apply_highlights()
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("core_picker_hl", { clear = true }),
    callback = M.apply_highlights,
  })

  ---@diagnostic disable-next-line: duplicate-set-field
  vim.ui.select = function(list, opts, on_choice)
    opts = opts or {}
    local fmt = opts.format_item or tostring
    local items = {}
    for idx, raw in ipairs(list or {}) do
      local label = (fmt(raw) or ""):gsub("\r?\n", " ")
      items[#items + 1] = {
        icon = string.format("%d. ", idx),
        icon_hl = "PickerMatch",
        display = label,
        search_key = label,
        _direct_pos = true,
        raw = raw,
        idx = idx,
      }
    end
    local title = ((opts.prompt or "SELECT"):gsub(":%s*$", "")):upper():sub(1, 14)
    M.open({
      origin_win = vim.api.nvim_get_current_win(),
      title = title ~= "" and title or "SELECT",
      badge_hl = "PickerBadgeMauve",
      preview = false,
      placeholder = "Choose option…",
      items = items,
      on_accept = function(chosen)
        on_choice(chosen.raw, chosen.idx)
      end,
      on_cancel = function()
        on_choice(nil, nil)
      end,
    })
  end
end

return M
