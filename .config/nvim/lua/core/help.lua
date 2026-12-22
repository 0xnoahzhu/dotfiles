-- =============================================================================
-- Native H4 Dual-Column Full-Stack Workspace Manual (`<Space>?` / `:Manual`)
-- =============================================================================
-- Design H4 (Unified with 2:V3 Dual-Column Explorer):
--   - Top Band   (Surface0): `[ MANUAL ]  <Active Chapter>     /:Search · q:Close`
--   - Left Pane  (Deep)    : Chapter list (`j/k`, `Ctrl-j/k`, `1..7` to switch)
--   - Right Pane (Mantle)  : Side-by-side Neovim, Tmux, Ghostty & Shell CLI keys
--                            (`Ctrl-d` / `Ctrl-u` or `J` / `K` scrolls long pages)
--   - Press `/` anytime to filter across all chapters simultaneously
--   - Hardware block cursor is hidden in normal navigation and restored on `/` or exit.

local M = {}

local api, fn = vim.api, vim.fn
local theme = require("core.theme")
local ns = api.nvim_create_namespace("core_help_h4")

local chapters = {
  {
    title = "Themes & Opacity",
    sections = {
      {
        heading = "NEOVIM",
        color = "HelpSecGreen",
        items = {
          { "<Space>ut / :Theme",    "Dual-column (Dark | Light) live theme switcher (22 palettes)" },
          { "Tab  (in Theme UI)",    "Switch between DARK and LIGHT columns without eye flash" },
          { "Ctrl-o (in Theme UI)",  "Cycle synchronized glass opacity presets live" },
          { "<Space>uo / :Opacity",  "Open dedicated synchronized opacity picker (100%..70%)" },
          { "u  (on Dashboard)",     "Launch dual-column Theme Switcher directly from Dashboard" },
        },
      },
      {
        heading = "TMUX & GHOSTTY",
        color = "HelpSecYellow",
        items = {
          { "Ctrl-a u",              "Open live dual-column Theme Switcher popup in Tmux" },
          { "Ctrl-a O",              "Open synchronized Opacity popup in Tmux" },
          { "Cmd+Shift+U",           "Toggle Ghostty window transparency on/off immediately" },
          { "Cmd+Shift+,",           "Reload Ghostty configuration manually" },
        },
      },
      {
        heading = "SHELL CLI",
        color = "HelpSecMauve",
        items = {
          { "theme",                 "Open interactive dual-column Theme TUI in terminal" },
          { "theme <name> / --list", "Switch directly (e.g. theme graphite / gruvbox / macos-light)" },
          { "opacity [85|100|toggle]", "Open Opacity TUI or set synchronized glass percentage" },
        },
      },
    },
  },
  {
    title = "Tmux & Hop",
    sections = {
      {
        heading = "HOP SESSION & PROJECT SWITCHER",
        color = "HelpSecGreen",
        items = {
          { "Cmd+J / Cmd+K",         "Open Hop session & zoxide switcher from Ghostty" },
          { "Ctrl-a T",              "Open Hop popup from inside Tmux" },
          { "hop / t  (Shell CLI)",  "Launch Hop directly from zsh prompt" },
          { "^a / ^t / ^x / ^f",     "Inside Hop: All (^a), Tmux (^t), Zoxide (^x), Find dirs (^f)" },
          { "^d  (inside Hop)",      "Kill selected Tmux session live without leaving Hop" },
        },
      },
      {
        heading = "TMUX TABS, PANES & RENAME",
        color = "HelpSecYellow",
        items = {
          { "Ctrl-h / j / k / l",    "Seamless navigation across both Neovim splits & Tmux panes" },
          { "Ctrl-a c / Ctrl-a x",   "Create new Tmux tab (c) or close active pane (x)" },
          { "Ctrl-a | / Ctrl-a -",   "Split pane right (|) or below (-) in current directory" },
          { "Ctrl-a , / 2xClick Tab", "Open 3-band Rename Tab modal (empty input resets auto-name)" },
          { "Ctrl-a $ / 2xClick Right", "Open 3-band Rename Session modal" },
          { "Ctrl-a z",              "Toggle fullscreen zoom on current Tmux pane" },
        },
      },
      {
        heading = "COPY MODE & SERVER",
        color = "HelpSecMauve",
        items = {
          { "Mouse Drag",            "Select text with mouse to copy directly to macOS (OSC 52)" },
          { "Ctrl-a [ -> v -> y",    "Vi copy mode: enter ([), select (v / Ctrl-v), yank (y)" },
          { "Ctrl-a r / tk (CLI)",   "Reload tmux.conf live (Ctrl-a r) or kill Tmux server (tk)" },
          { "Ctrl-a ? / keys (CLI)", "Open this H4 Workspace Manual anywhere in Tmux or zsh" },
        },
      },
    },
  },
  {
    title = "Picker & Search",
    sections = {
      {
        heading = "SPOTLIGHT PICKER (1:V3)",
        color = "HelpSecGreen",
        items = {
          { "<Space><Space> / ff",   "Find workspace files (compact single-column Spotlight)" },
          { "<Space>fg / <Space>/",  "Live ripgrep text search across workspace" },
          { "<Space>fw",             "Grep word under cursor or active visual selection" },
          { "<Space>fb / <Space>fr", "Switch open buffers (fb) or recent files (fr)" },
          { "<Space>fd / <Space>fs", "Workspace diagnostics (fd) or LSP document symbols (fs)" },
          { "<Space>fk / <Space>fh", "Search all keymaps (fk) or Neovim :help pages (fh)" },
        },
      },
      {
        heading = "INSIDE PICKER CONTROLS",
        color = "HelpSecYellow",
        items = {
          { "Tab",                   "Toggle right-hand Treesitter code preview drawer on demand" },
          { "Ctrl-j / Ctrl-k",       "Move selection down / up" },
          { "Ctrl-d / Ctrl-u",       "Scroll preview drawer down / up (or clear input when closed)" },
          { "Enter / Esc",           "Open selected item (Enter) or close picker (Esc)" },
        },
      },
    },
  },
  {
    title = "File Explorer",
    sections = {
      {
        heading = "FLOATING DUAL-COLUMN CARD (2:V3)",
        color = "HelpSecGreen",
        items = {
          { "<Space>e",              "Toggle centered dual-column Miller directory card" },
          { "-",                     "Open Explorer revealing the current buffer's file" },
          { "j / k  or  Ctrl-j / k", "Move down / up (focus stays locked inside Explorer)" },
          { "l / Enter / Ctrl-l",    "Enter directory or open file (auto-closes card)" },
          { "h / BS / - / Ctrl-h",   "Go up to parent directory" },
        },
      },
      {
        heading = "FILE OPERATIONS",
        color = "HelpSecYellow",
        items = {
          { "a",                     "Create new file or directory (trailing / creates folder)" },
          { "r",                     "Rename selected file or directory in 3-band modal" },
          { "d",                     "Move selected file or directory safely to macOS ~/.Trash" },
          { "v / s",                 "Open file in vertical split (v) or horizontal split (s)" },
          { "H / R",                 "Toggle hidden dotfiles (H) or refresh directory & Git (R)" },
          { "y / Y",                 "Copy relative path (y) or absolute path (Y) to clipboard" },
        },
      },
    },
  },
  {
    title = "LSP & Completion",
    sections = {
      {
        heading = "NAVIGATION & LEFT-BAR CARDS (4:V2)",
        color = "HelpSecGreen",
        items = {
          { "gd / gr / gI / gy",     "Goto Definition, References, Implementation, or Type Def" },
          { "gD",                    "Goto Declaration" },
          { "K  (2nd K focuses)",    "Hover documentation card (press K again to scroll/copy)" },
          { "gK / Ctrl-k (Insert)",  "Signature help card" },
          { "<Space>ca / <Space>cr", "Code Action picker (ca) or 3-band Rename Symbol modal (cr)" },
          { "<Space>cd / ]d / [d",   "Line diagnostics card (cd) or jump next/prev diagnostic" },
          { "]e / [e",               "Jump directly to next / previous Error diagnostic" },
        },
      },
      {
        heading = "COMPLETION (3:V2+V3) & TOOLCHAIN",
        color = "HelpSecYellow",
        items = {
          { "Ctrl-Space",            "Trigger LSP or buffer fuzzy completion manually" },
          { "Ctrl-j / Ctrl-k / Tab", "Select next/prev completion item or jump snippet placeholder" },
          { "Enter / Ctrl-e",        "Confirm selected completion (Enter) or abort menu (Ctrl-e)" },
          { "<Space>cf / <Space>uf", "Format buffer via Conform (cf) or toggle format-on-save (uf)" },
          { "<Space>uh",             "Toggle inline LSP inlay type hints" },
          { "<Space>lt / :Tools",    "Inspect status of all 24 LSP servers, formatters & CLI tools" },
          { "<Space>pu / <Space>ps", "Update headless plugins (:packupdate) or check plugin status" },
        },
      },
    },
  },
  {
    title = "Git & Lazygit",
    sections = {
      {
        heading = "FULLSCREEN LAZYGIT",
        color = "HelpSecGreen",
        items = {
          { "<Space>gg",             "Open edge-to-edge fullscreen Lazygit inside Neovim (q exits)" },
          { "lg  (Shell CLI)",       "Launch Lazygit directly from zsh" },
        },
      },
      {
        heading = "NATIVE GIT HUNKS & BLAME (vim.diff)",
        color = "HelpSecYellow",
        items = {
          { "]h / [h",               "Jump to next / previous modified Git hunk in buffer" },
          { "<Space>hp",             "Preview current Git hunk unified diff in green left-bar card" },
          { "<Space>hb",             "Show Git blame commit SHA, author, timestamp & summary" },
          { "<Space>hr",             "Reset current Git hunk back to HEAD" },
        },
      },
    },
  },
  {
    title = "Buffers & Editor",
    sections = {
      {
        heading = "BUFFERS, WINDOWS & JUMP",
        color = "HelpSecGreen",
        items = {
          { "s + <2 chars>",         "2-character screen jump with sharp square target badges" },
          { "Shift-h / Shift-l",     "Switch to previous / next open buffer ([b / ]b)" },
          { "<Space>bb / <Space>bd", "Alternate buffer (bb) or smart delete buffer (bd)" },
          { "<Space>| / \\ / sv",    "Split Neovim window right (also <Space>w| / <Space>wv)" },
          { "<Space>- / sh",         "Split Neovim window below (also <Space>w- / <Space>ws)" },
          { "<Space>wd / sx / wm",   "Close split (wd/sx), switch (ww), zoom (wm), equalize (w=)" },
          { "<Space>; / :Dashboard", "Return to V3 minimalist workspace dashboard" },
        },
      },
      {
        heading = "COMMAND RAIL (7:V7) & HELP",
        color = "HelpSecYellow",
        items = {
          { ": / / / ?",             "In-place bottom command/search rail (Tab opens upward pum)" },
          { "<Space>? / :Manual",    "Open this H4 Dual-Column Workspace Manual" },
          { ":h workspace",          "Open plain Vim help reference manual" },
        },
      },
    },
  },
}

local active_state = nil
local saved_guicursor = nil

local function hide_cursor()
  if fn.mode():sub(1, 1) == "c" then
    return
  end
  if not saved_guicursor then
    local cur = vim.o.guicursor
    if cur and cur ~= "" and not cur:find("HideCursor", 1, true) then
      saved_guicursor = cur
    else
      saved_guicursor = "n-v-c-sm:block,i-ci-ve:ver25,r-cr-o:hor20"
    end
  end
  api.nvim_set_hl(0, "HelpHideCursor", { blend = 100, nocombine = true })
  vim.o.guicursor = "a:HelpHideCursor"
end

local function restore_cursor()
  if saved_guicursor then
    if vim.o.guicursor == "a:HelpHideCursor" then
      vim.o.guicursor = saved_guicursor
    end
    saved_guicursor = nil
  end
end

function M.apply_highlights()
  local c = theme.palette
  local bfg = c.badge_fg or c.crust
  local hl = function(name, val)
    api.nvim_set_hl(0, name, val)
  end
  hl("HelpHdrBg",      { fg = c.text, bg = c.surface0, bold = true })
  hl("HelpHdrBadge",   { fg = bfg, bg = c.primary, bold = true })
  hl("HelpHdrHint",    { fg = c.overlay1, bg = c.surface0 })
  hl("HelpNavBg",      { fg = c.subtext0, bg = c.deep })
  hl("HelpNavSel",     { fg = c.text, bg = c.surface0, bold = true })
  hl("HelpNavBar",     { fg = c.green, bg = c.surface0, bold = true })
  hl("HelpNavNum",     { fg = c.overlay1 })
  hl("HelpBodyBg",     { fg = c.text, bg = c.mantle })
  hl("HelpSecGreen",   { fg = c.green, bold = true })
  hl("HelpSecYellow",  { fg = c.yellow, bold = true })
  hl("HelpSecMauve",   { fg = c.mauve, bold = true })
  hl("HelpKey",        { fg = c.blue, bold = true })
  hl("HelpDesc",       { fg = c.text })
  hl("HelpRule",       { fg = c.surface0 })
  hl("HelpFooterBg",   { fg = c.subtext0, bg = c.crust })
  hl("HelpSearchBg",   { fg = c.text, bg = c.crust, bold = true })
  hl("HelpHideCursor", { blend = 100, nocombine = true })
end

function M.close()
  local st = active_state
  if not st then
    return
  end
  active_state = nil
  vim.cmd("stopinsert")
  restore_cursor()
  for _, w in ipairs(st.wins) do
    if w and api.nvim_win_is_valid(w) then
      pcall(api.nvim_win_close, w, true)
    end
  end
  for _, b in ipairs(st.bufs) do
    if b and api.nvim_buf_is_valid(b) then
      pcall(api.nvim_buf_delete, b, { force = true })
    end
  end
  if st.origin_win and api.nvim_win_is_valid(st.origin_win) then
    pcall(api.nvim_set_current_win, st.origin_win)
  end
end

local function build_detail_lines(st, right_w)
  local lines, marks = {}, {}
  local q = vim.trim(st.query or ""):lower()

  if q ~= "" then
    local tokens = vim.split(q, "%s+", { trimempty = true })
    local hits = 0
    for _, ch in ipairs(chapters) do
      local ch_matches = {}
      for _, sec in ipairs(ch.sections) do
        for _, it in ipairs(sec.items) do
          local hay = (ch.title .. " " .. sec.heading .. " " .. it[1] .. " " .. it[2]):lower()
          local ok = true
          for _, t in ipairs(tokens) do
            if not hay:find(t, 1, true) then
              ok = false
              break
            end
          end
          if ok then
            ch_matches[#ch_matches + 1] = it
          end
        end
      end
      if #ch_matches > 0 then
        if #lines > 0 then
          lines[#lines + 1] = ""
        end
        local hdr = "  " .. ch.title:upper()
        lines[#lines + 1] = hdr
        marks[#marks + 1] = { row = #lines - 1, s = 0, e = #hdr, hl = "HelpSecGreen" }
        for _, it in ipairs(ch_matches) do
          hits = hits + 1
          local kcol = string.format("  %-24s ", it[1])
          local line = kcol .. it[2]
          lines[#lines + 1] = line
          marks[#marks + 1] = { row = #lines - 1, s = 2, e = #kcol, hl = "HelpKey" }
        end
      end
    end
    if hits == 0 then
      lines[1] = ""
      lines[2] = "  No matching shortcuts or commands for '" .. st.query .. "'"
      marks[1] = { row = 1, s = 0, e = #lines[2], hl = "HelpNavNum" }
    end
    return lines, marks
  end

  local ch = chapters[st.chap]
  for s_idx, sec in ipairs(ch.sections) do
    if s_idx > 1 then
      lines[#lines + 1] = ""
    end
    local h_txt = "  " .. sec.heading
    lines[#lines + 1] = h_txt
    marks[#marks + 1] = { row = #lines - 1, s = 0, e = #h_txt, hl = sec.color or "HelpSecGreen" }
    for _, it in ipairs(sec.items) do
      local kcol = string.format("  %-24s ", it[1])
      local d_txt = it[2]
      local max_d = math.max(18, right_w - 28)
      if fn.strdisplaywidth(d_txt) > max_d then
        d_txt = d_txt:sub(1, max_d - 1) .. "…"
      end
      lines[#lines + 1] = kcol .. d_txt
      marks[#marks + 1] = { row = #lines - 1, s = 2, e = #kcol, hl = "HelpKey" }
    end
  end
  return lines, marks
end

function M.open(initial_chapter)
  M.close()
  M.apply_highlights()

  local origin_win = api.nvim_get_current_win()
  local W = math.min(104, math.max(72, math.floor(vim.o.columns * 0.80)))
  local LW = 24
  local RW = W - LW
  local body_h = math.min(20, math.max(10, vim.o.lines - 8))
  local total_h = body_h + 2
  local row = math.max(1, math.floor((vim.o.lines - total_h) * 0.45))
  local col = math.max(0, math.floor((vim.o.columns - W) / 2))

  local function mk_buf()
    local b = api.nvim_create_buf(false, true)
    vim.bo[b].buftype = "nofile"
    vim.bo[b].bufhidden = "wipe"
    vim.bo[b].swapfile = false
    vim.bo[b].undolevels = -1
    return b
  end

  local hdr_buf, nav_buf, body_buf, ftr_buf = mk_buf(), mk_buf(), mk_buf(), mk_buf()
  local base = { style = "minimal", relative = "editor", border = "none", zindex = 185 }

  local hdr_win = api.nvim_open_win(hdr_buf, false, vim.tbl_extend("force", base, {
    row = row, col = col, width = W, height = 1, focusable = false, mouse = false,
  }))
  local nav_win = api.nvim_open_win(nav_buf, true, vim.tbl_extend("force", base, {
    row = row + 1, col = col, width = LW, height = body_h, focusable = true,
  }))
  local body_win = api.nvim_open_win(body_buf, false, vim.tbl_extend("force", base, {
    row = row + 1, col = col + LW, width = RW, height = body_h, focusable = false,
  }))
  local ftr_win = api.nvim_open_win(ftr_buf, false, vim.tbl_extend("force", base, {
    row = row + 1 + body_h, col = col, width = W, height = 1, focusable = false, mouse = false,
  }))

  local st = {
    origin_win = origin_win,
    wins = { hdr_win, nav_win, body_win, ftr_win },
    bufs = { hdr_buf, nav_buf, body_buf, ftr_buf },
    chap = tonumber(initial_chapter) or 1,
    scroll = 1,
    searching = false,
    query = "",
  }
  st.chap = math.max(1, math.min(#chapters, st.chap))
  active_state = st

  local function render()
    if active_state ~= st or not api.nvim_buf_is_valid(nav_buf) then
      return
    end
    M.apply_highlights()
    vim.wo[hdr_win].winhl = st.searching and "Normal:HelpSearchBg" or "Normal:HelpHdrBg"
    vim.wo[nav_win].winhl = "Normal:HelpNavBg"
    vim.wo[body_win].winhl = "Normal:HelpBodyBg"
    vim.wo[ftr_win].winhl = "Normal:HelpFooterBg"

    -- 1. Header or Active Search Bar
    api.nvim_buf_clear_namespace(hdr_buf, ns, 0, -1)
    if st.searching or st.query ~= "" then
      local badge = " SEARCH "
      local prompt = st.searching and (st.query .. "█") or st.query
      local hline = badge .. " ❯ " .. prompt
      vim.bo[hdr_buf].modifiable = true
      api.nvim_buf_set_lines(hdr_buf, 0, -1, false, { hline })
      vim.bo[hdr_buf].modifiable = false
      api.nvim_buf_set_extmark(hdr_buf, ns, 0, 0, { end_col = #badge, hl_group = "HelpHdrBadge" })
      api.nvim_buf_set_extmark(hdr_buf, ns, 0, 0, {
        virt_text = { { st.searching and "Enter:Done  Esc:Clear  " or "/:Edit  Esc:Clear  ", "HelpNavNum" } },
        virt_text_pos = "right_align",
      })
    else
      local badge = " MANUAL "
      local title = "  " .. chapters[st.chap].title
      local hline = badge .. title
      vim.bo[hdr_buf].modifiable = true
      api.nvim_buf_set_lines(hdr_buf, 0, -1, false, { hline })
      vim.bo[hdr_buf].modifiable = false
      api.nvim_buf_set_extmark(hdr_buf, ns, 0, 0, { end_col = #badge, hl_group = "HelpHdrBadge" })
      api.nvim_buf_set_extmark(hdr_buf, ns, 0, 0, {
        virt_text = { { "/:Search  1-7:Chapter  q:Close  ", "HelpHdrHint" } },
        virt_text_pos = "right_align",
      })
    end

    -- 2. Left Chapters Column
    local n_lines = { "" }
    for idx, ch in ipairs(chapters) do
      local is_sel = (st.query == "" and idx == st.chap)
      local bar = is_sel and "▌ " or "  "
      n_lines[#n_lines + 1] = string.format("%s%d. %s", bar, idx, ch.title)
    end
    vim.bo[nav_buf].modifiable = true
    api.nvim_buf_set_lines(nav_buf, 0, -1, false, n_lines)
    vim.bo[nav_buf].modifiable = false
    api.nvim_buf_clear_namespace(nav_buf, ns, 0, -1)

    for idx = 1, #chapters do
      local r0 = idx
      local is_sel = (st.query == "" and idx == st.chap)
      if is_sel then
        api.nvim_buf_set_extmark(nav_buf, ns, r0, 0, { line_hl_group = "HelpNavSel", priority = 90 })
        api.nvim_buf_set_extmark(nav_buf, ns, r0, 0, { end_col = #"▌ ", hl_group = "HelpNavBar", priority = 120 })
      else
        api.nvim_buf_set_extmark(nav_buf, ns, r0, 2, { end_col = 4, hl_group = "HelpNavNum", priority = 110 })
      end
    end

    -- 3. Right Detail Column
    local d_lines, d_marks = build_detail_lines(st, RW)
    local max_scroll = math.max(1, #d_lines - body_h + 2)
    st.scroll = math.max(1, math.min(st.scroll, max_scroll))

    local padded_d = { "" }
    for _, l in ipairs(d_lines) do
      padded_d[#padded_d + 1] = l
    end
    vim.bo[body_buf].modifiable = true
    api.nvim_buf_set_lines(body_buf, 0, -1, false, padded_d)
    vim.bo[body_buf].modifiable = false
    api.nvim_buf_clear_namespace(body_buf, ns, 0, -1)
    for _, m in ipairs(d_marks) do
      api.nvim_buf_set_extmark(body_buf, ns, m.row + 1, m.s, {
        end_col = m.e,
        hl_group = m.hl,
        priority = 120,
      })
    end
    api.nvim_win_call(body_win, function()
      fn.winrestview({ topline = st.scroll, leftcol = 0 })
    end)

    -- 4. Footer
    local scroll_hint = #d_lines > (body_h - 1) and "   J/K or ^D/^U:Scroll Detail" or ""
    local ftr = "  j/k:Chapter" .. scroll_hint .. "   /:Search All   Tmux:Ctrl-a ?   CLI:keys"
    vim.bo[ftr_buf].modifiable = true
    api.nvim_buf_set_lines(ftr_buf, 0, -1, false, { ftr })
    vim.bo[ftr_buf].modifiable = false

    api.nvim_win_call(nav_win, function()
      fn.winrestview({ topline = 1, leftcol = 0, lnum = st.chap + 1, col = 0 })
    end)
  end

  local function move_chap(delta)
    if st.query ~= "" then
      st.query = ""
    end
    st.chap = ((st.chap - 1 + delta) % #chapters) + 1
    st.scroll = 1
    render()
  end

  local function scroll_detail(delta)
    st.scroll = math.max(1, st.scroll + delta)
    render()
  end

  local function run_inline_search()
    st.searching = true
    st.scroll = 1
    render()
    while st.searching and active_state == st do
      vim.cmd.redraw()
      local ok, ch = pcall(fn.getcharstr)
      if not ok or not ch or ch == "" then
        break
      end
      if ch == "\27" then
        st.searching = false
        st.query = ""
        st.scroll = 1
        break
      elseif ch == "\r" or ch == "\n" then
        st.searching = false
        break
      elseif ch == "\127" or ch == "\b" or ch == api.nvim_replace_termcodes("<BS>", true, false, true) then
        if #st.query > 0 then
          st.query = st.query:sub(1, -2)
          st.scroll = 1
        else
          st.searching = false
          break
        end
      elseif ch == "\21" then
        st.query = ""
        st.scroll = 1
      elseif ch:byte(1) and ch:byte(1) >= 32 then
        st.query = st.query .. ch
        st.scroll = 1
      end
      render()
    end
    render()
  end

  local kopts = { buffer = nav_buf, silent = true, nowait = true }
  vim.keymap.set("n", "j", function() move_chap(1) end, kopts)
  vim.keymap.set("n", "k", function() move_chap(-1) end, kopts)
  vim.keymap.set("n", "<Down>", function() move_chap(1) end, kopts)
  vim.keymap.set("n", "<Up>", function() move_chap(-1) end, kopts)
  vim.keymap.set("n", "<C-j>", function() move_chap(1) end, kopts)
  vim.keymap.set("n", "<C-k>", function() move_chap(-1) end, kopts)
  vim.keymap.set("n", "<C-n>", function() move_chap(1) end, kopts)
  vim.keymap.set("n", "<C-p>", function() move_chap(-1) end, kopts)
  vim.keymap.set("n", "<Tab>", function() move_chap(1) end, kopts)
  vim.keymap.set("n", "<S-Tab>", function() move_chap(-1) end, kopts)
  vim.keymap.set("n", "J", function() scroll_detail(4) end, kopts)
  vim.keymap.set("n", "K", function() scroll_detail(-4) end, kopts)
  vim.keymap.set("n", "<C-d>", function() scroll_detail(6) end, kopts)
  vim.keymap.set("n", "<C-u>", function() scroll_detail(-6) end, kopts)
  vim.keymap.set("n", "<ScrollWheelDown>", function() scroll_detail(2) end, kopts)
  vim.keymap.set("n", "<ScrollWheelUp>", function() scroll_detail(-2) end, kopts)
  vim.keymap.set("n", "/", run_inline_search, kopts)

  for idx = 1, #chapters do
    vim.keymap.set("n", tostring(idx), function()
      st.query = ""
      st.chap = idx
      st.scroll = 1
      render()
    end, kopts)
  end

  for _, key in ipairs({ "<C-h>", "<C-l>", "<C-w>" }) do
    vim.keymap.set("n", key, "<Nop>", kopts)
  end

  vim.keymap.set("n", "<Esc>", function()
    if st.query ~= "" then
      st.query = ""
      st.scroll = 1
      render()
    else
      M.close()
    end
  end, kopts)
  vim.keymap.set("n", "q", M.close, kopts)
  vim.keymap.set("n", "<Space>?", M.close, kopts)

  api.nvim_create_autocmd("WinLeave", {
    buffer = nav_buf,
    callback = function()
      vim.schedule(function()
        if active_state == st and api.nvim_win_is_valid(nav_win) then
          pcall(api.nvim_set_current_win, nav_win)
        end
      end)
    end,
  })

  hide_cursor()
  render()
end

function M.setup()
  M.apply_highlights()
  local aug = api.nvim_create_augroup("core_help_h4", { clear = true })
  api.nvim_create_autocmd("ColorScheme", {
    group = aug,
    callback = M.apply_highlights,
  })
  api.nvim_create_autocmd("VimLeavePre", {
    group = aug,
    callback = restore_cursor,
  })

  api.nvim_create_user_command("Manual", function(ctx)
    M.open(ctx.args ~= "" and ctx.args or nil)
  end, { nargs = "?", desc = "Open H4 Dual-Column Workspace Manual" })

  api.nvim_create_user_command("Cheatsheet", function(ctx)
    M.open(ctx.args ~= "" and ctx.args or nil)
  end, { nargs = "?", desc = "Open H4 Dual-Column Workspace Manual" })

  vim.keymap.set("n", "<leader>?", function() M.open() end, { desc = "Workspace Manual & Keymaps" })
end

return M
