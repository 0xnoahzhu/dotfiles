-- =============================================================================
-- Native D2 Frameless Frosted-Glass Dashboard with Hairline Dividers
-- =============================================================================
-- Design D2:
--   - Zero outer solid box (`bg = "NONE"`), fusing directly into Ghostty glass
--   - Top Header   : `[ NVIM ]  ~/Workspace/...                         0.13.0`
--   - Top Hairline : Subtle low-contrast `─` rule (`surface1`, `bg = "NONE"`)
--   - Actions      : Frameless rows; only active row lights up (`▌` + `[ f ]`)
--   - Bot Hairline : Subtle low-contrast `─` rule (`surface1`, `bg = "NONE"`)
--   - Footer       : `⚡ 5.1ms · 24/24 tools                             main`
--   - Scroll-locked (`topline = 1`), statusline & hardware cursor hidden while
--     on Dashboard, restored automatically on file open / Picker / `:` cmdline.

local M = {}

local api, fn = vim.api, vim.fn
local theme = require("core.theme")
local ns = api.nvim_create_namespace("core_dashboard")

local state = {
  buf = -1,
  win = -1,
  sel = 1,
  branch = "",
  boot_ms = nil,
  tools_ready = nil,
  tools_total = 24,
  stdin_read = false,
  saved_guicursor = nil,
}

local function open_obsidian()
  local direct = vim.env.OBSIDIAN_VAULT_NOAH
  if direct and direct ~= "" and vim.uv.fs_stat(fn.expand(direct)) then
    require("core.picker").files({ cwd = fn.expand(direct) })
    return
  end
  local vaults_json = vim.env.OBSIDIAN_VAULTS
  if vaults_json and vaults_json ~= "" then
    local ok, tbl = pcall(vim.json.decode, vaults_json)
    if ok and type(tbl) == "table" then
      for _, p in pairs(tbl) do
        local exp = fn.expand(p)
        if vim.uv.fs_stat(exp) then
          require("core.picker").files({ cwd = exp })
          return
        end
      end
    end
  end
  vim.notify("No Obsidian vault configured in environment", vim.log.levels.WARN)
end

local actions = {
  {
    key = "f",
    icon = "",
    icon_hl = "IconBlue",
    label = "Find File",
    sub = "workspace files",
    run = function() require("core.picker").files() end,
  },
  {
    key = "r",
    icon = "󰄉",
    icon_hl = "IconMauve",
    label = "Recent Files",
    sub = "recent history",
    run = function() require("core.picker").recent() end,
  },
  {
    key = "g",
    icon = "󰈞",
    icon_hl = "IconTeal",
    label = "Live Grep",
    sub = "ripgrep search",
    run = function() require("core.picker").grep() end,
  },
  {
    key = "e",
    icon = "",
    icon_hl = "IconBlue",
    label = "Explorer",
    sub = "directory card",
    run = function() require("core.explorer").open(vim.uv.cwd()) end,
  },
  {
    key = "o",
    icon = "󰍔",
    icon_hl = "IconYellow",
    label = "Obsidian Vault",
    sub = "knowledge notes",
    run = open_obsidian,
  },
  {
    key = "u",
    icon = "󰏘",
    icon_hl = "IconGreen",
    label = "Switch Theme",
    sub = "22 palettes",
    run = function() require("core.theme").pick() end,
  },
  {
    key = "c",
    icon = "",
    icon_hl = "IconPeach",
    label = "Neovim Config",
    sub = "~/.config/nvim",
    run = function() require("core.picker").files({ cwd = fn.stdpath("config") }) end,
  },
  {
    key = "?",
    icon = "󰋖",
    icon_hl = "IconSky",
    label = "Workspace Manual",
    sub = "nvim · tmux · cli",
    run = function() require("core.help").open() end,
  },
  {
    key = "q",
    icon = "󰗼",
    icon_hl = "IconRed",
    label = "Quit",
    sub = "exit session",
    run = function() vim.cmd("qa") end,
  },
}

function M.apply_highlights()
  local c = theme.palette
  local bfg = c.badge_fg or c.crust
  local hl = function(name, val)
    api.nvim_set_hl(0, name, val)
  end
  hl("DashHdrBg",      { fg = c.text, bg = "NONE", bold = true })
  hl("DashHdrVer",     { fg = c.overlay1, bg = "NONE" })
  hl("DashHdrBadge",   { fg = bfg, bg = c.primary, bold = true })
  hl("DashRule",       { fg = c.surface1, bg = "NONE" })
  hl("DashBodyBg",     { fg = c.subtext1, bg = "NONE" })
  hl("DashSub",        { fg = c.overlay0, bg = "NONE" })
  hl("DashSubSel",     { fg = c.subtext0, bg = c.surface0 })
  hl("DashRowSel",     { fg = c.text, bg = c.surface0, bold = true })
  hl("DashBarGreen",   { fg = c.green, bg = c.surface0, bold = true })
  hl("DashKey",        { fg = c.subtext0, bg = "NONE", bold = true })
  hl("DashKeySel",     { fg = bfg, bg = c.green, bold = true })
  hl("DashFtrBg",      { fg = c.overlay1, bg = "NONE" })
  hl("DashFtrBolt",    { fg = c.yellow, bg = "NONE", bold = true })
  hl("DashFtrBranch",  { fg = c.mauve, bg = "NONE" })
  hl("DashHideCursor", { blend = 100, nocombine = true })
end

local function hide_cursor()
  if fn.mode():sub(1, 1) == "c" then
    return
  end
  if not state.saved_guicursor then
    local cur = vim.o.guicursor
    if cur and cur ~= "" and not cur:find("HideCursor", 1, true) then
      state.saved_guicursor = cur
    else
      state.saved_guicursor = "n-v-c-sm:block,i-ci-ve:ver25,r-cr-o:hor20"
    end
  end
  api.nvim_set_hl(0, "DashHideCursor", { blend = 100, nocombine = true })
  vim.o.guicursor = "a:DashHideCursor"
end

local function restore_cursor()
  if state.saved_guicursor then
    if vim.o.guicursor == "a:DashHideCursor" then
      vim.o.guicursor = state.saved_guicursor
    end
    state.saved_guicursor = nil
  end
end

local function count_ready_tools()
  if state.tools_ready ~= nil then
    return state.tools_ready, state.tools_total
  end
  local bins = {
    "vtsls", "vscode-eslint-language-server", "vscode-html-language-server",
    "vscode-css-language-server", "tailwindcss-language-server", "gopls",
    "rust-analyzer", "pyright-langserver", "ruff", "lua-language-server",
    "vscode-json-language-server", "marksman", "bash-language-server",
    "docker-langserver", "docker-compose-langserver", "buf",
    "prettierd", "stylua", "gofumpt", "rustfmt", "shfmt",
    "rg", "fd", "tree-sitter",
  }
  local n = 0
  for _, b in ipairs(bins) do
    if fn.executable(b) == 1 then
      n = n + 1
    end
  end
  state.tools_ready = n
  state.tools_total = #bins
  return n, #bins
end

local function select_tier(win_w, win_h)
  local n_act = #actions
  if win_w >= 160 and win_h >= 36 then
    -- Fullscreen XL: 66 cols wide, spacious 2-row pitch between actions
    local body_rows = (n_act * 2 - 1) + 4 -- 2 top pad + actions + spacers + 2 bot pad
    return {
      tier = "xl",
      w = 66,
      h = 1 + body_rows + 1, -- 21 rows
      act_start = 4,
      act_step = 2,
      show_sub = true,
      pad_x = 3,
    }
  elseif win_w >= 120 and win_h >= 28 then
    -- Medium: 54 cols wide, 1-row pitch + sublabels
    local body_rows = n_act + 4 -- 2 top pad + 8 actions + 2 bot pad
    return {
      tier = "md",
      w = 54,
      h = 1 + body_rows + 1, -- 14 rows
      act_start = 4,
      act_step = 1,
      show_sub = true,
      pad_x = 3,
    }
  else
    -- Compact: 44 cols wide
    local body_rows = n_act + 2 -- 1 top pad + 8 actions + 1 bot pad
    return {
      tier = "sm",
      w = math.min(44, math.max(34, win_w - 4)),
      h = 1 + body_rows + 1, -- 12 rows
      act_start = 3,
      act_step = 1,
      show_sub = false,
      pad_x = 2,
    }
  end
end

function M.render()
  if not api.nvim_buf_is_valid(state.buf) then
    return
  end
  local win = fn.bufwinid(state.buf)
  if win == -1 then
    return
  end

  local win_w = api.nvim_win_get_width(win)
  local win_h = api.nvim_win_get_height(win)
  local spec = select_tier(win_w, win_h)
  local W, TOTAL_H = spec.w, spec.h

  local top_pad = math.max(1, math.floor((win_h - TOTAL_H) / 2))
  local left_pad = math.max(0, math.floor((win_w - W) / 2))
  local margin = string.rep(" ", left_pad)

  local v = vim.version()
  local ver_str = string.format("%d.%d.%d", v.major, v.minor, v.patch)
  local ready, total = count_ready_tools()
  local ms_str = string.format("%.1fms", state.boot_ms or 4.5)

  local cwd_short = fn.fnamemodify(vim.uv.cwd() or "", ":~")
  local max_cwd = W - 18
  if fn.strdisplaywidth(cwd_short) > max_cwd then
    cwd_short = "…" .. cwd_short:sub(-(max_cwd - 2))
  end

  local row_to_act = {}
  for idx = 1, #actions do
    row_to_act[spec.act_start + (idx - 1) * spec.act_step] = idx
  end

  local lines = {}
  local marks = {}

  for _ = 1, top_pad do
    lines[#lines + 1] = ""
  end

  local c0 = #margin

  for r = 1, TOTAL_H do
    local row0 = top_pad + r - 1
    local card_txt
    local base_hl = "DashBodyBg"
    local spans = {}
    local a_idx = row_to_act[r]

    if r == 1 then
      -- Frameless Header
      base_hl = "DashHdrBg"
      local badge = spec.tier == "xl" and "  NVIM  " or " NVIM "
      local title = "  " .. cwd_short
      local right = ver_str .. string.rep(" ", spec.pad_x)
      local gap = math.max(1, W - fn.strdisplaywidth(badge) - fn.strdisplaywidth(title) - fn.strdisplaywidth(right))
      card_txt = badge .. title .. string.rep(" ", gap) .. right
      spans[#spans + 1] = { c0, c0 + #badge, "DashHdrBadge" }
      spans[#spans + 1] = { c0 + #card_txt - #right, c0 + #card_txt, "DashHdrVer" }
    elseif r == 2 or r == TOTAL_H - 1 then
      -- Subtle Low-Contrast Hairline Divider (`D2`)
      base_hl = "DashRule"
      card_txt = string.rep("─", W)
    elseif a_idx then
      -- Interactive Action Row (Transparent when unselected, Surface0 strip when selected)
      local act = actions[a_idx]
      local is_sel = (a_idx == state.sel)
      if is_sel then
        base_hl = "DashRowSel"
      end
      local bar = is_sel and "▌ " or "  "
      local lead = string.rep(" ", spec.pad_x - 1)
      local ic_part = lead .. act.icon .. "  "
      local key_tile = " " .. act.key .. " "
      local trail = string.rep(" ", spec.pad_x)
      local sub_txt = spec.show_sub and (act.sub .. "   ") or ""

      local used_w = fn.strdisplaywidth(bar)
        + fn.strdisplaywidth(ic_part)
        + fn.strdisplaywidth(act.label)
        + fn.strdisplaywidth(sub_txt)
        + fn.strdisplaywidth(key_tile)
        + #trail
      local gap = math.max(1, W - used_w)
      card_txt = bar .. ic_part .. act.label .. string.rep(" ", gap) .. sub_txt .. key_tile .. trail

      if is_sel then
        spans[#spans + 1] = { c0, c0 + #bar, "DashBarGreen" }
      end
      local ic_s = c0 + #bar + #lead
      local ic_hl_def = api.nvim_get_hl(0, { name = act.icon_hl, link = false })
      local dyn_ic_hl = "DashActIcon" .. a_idx .. (is_sel and "Sel" or "")
      api.nvim_set_hl(0, dyn_ic_hl, {
        fg = ic_hl_def.fg,
        bg = is_sel and tonumber(theme.palette.surface0:sub(2), 16) or "NONE",
      })
      spans[#spans + 1] = { ic_s, ic_s + #act.icon, dyn_ic_hl }

      local key_s = c0 + #card_txt - #trail - #key_tile
      if sub_txt ~= "" then
        local sub_s = key_s - #sub_txt
        spans[#spans + 1] = { sub_s, key_s, is_sel and "DashSubSel" or "DashSub" }
      end
      spans[#spans + 1] = { key_s, key_s + #key_tile, is_sel and "DashKeySel" or "DashKey" }
    elseif r == TOTAL_H then
      -- Frameless Telemetry & Git Branch Footer
      base_hl = "DashFtrBg"
      local pad_s = string.rep(" ", spec.pad_x)
      local left_f = string.format("%s⚡ %s  ·  %d/%d tools", pad_s, ms_str, ready, total)
      local right_f = state.branch ~= "" and (" " .. state.branch .. pad_s) or ("j/k · Enter" .. pad_s)
      if fn.strdisplaywidth(right_f) > math.floor(W * 0.44) then
        right_f = " " .. state.branch:sub(1, math.floor(W * 0.36)) .. "…" .. pad_s
      end
      local gap = math.max(1, W - fn.strdisplaywidth(left_f) - fn.strdisplaywidth(right_f))
      card_txt = left_f .. string.rep(" ", gap) .. right_f
      spans[#spans + 1] = { c0 + #pad_s, c0 + #pad_s + #"⚡", "DashFtrBolt" }
      if state.branch ~= "" then
        spans[#spans + 1] = { c0 + #card_txt - #right_f, c0 + #card_txt, "DashFtrBranch" }
      end
    else
      card_txt = ""
    end

    lines[#lines + 1] = card_txt ~= "" and (margin .. card_txt) or ""
    if card_txt ~= "" then
      marks[#marks + 1] = { row0, c0, c0 + #card_txt, base_hl, 100 }
      for _, sp in ipairs(spans) do
        marks[#marks + 1] = { row0, sp[1], sp[2], sp[3], 150 }
      end
    end
  end

  local total_rows_written = #lines
  for _ = total_rows_written + 1, win_h do
    lines[#lines + 1] = ""
  end

  vim.bo[state.buf].modifiable = true
  api.nvim_buf_set_lines(state.buf, 0, -1, false, lines)
  vim.bo[state.buf].modifiable = false
  api.nvim_buf_clear_namespace(state.buf, ns, 0, -1)

  for _, m in ipairs(marks) do
    api.nvim_buf_set_extmark(state.buf, ns, m[1], m[2], {
      end_row = m[1],
      end_col = m[3],
      hl_group = m[4],
      priority = m[5],
    })
  end

  local active_row = top_pad + spec.act_start + (state.sel - 1) * spec.act_step
  api.nvim_win_call(win, function()
    if win_h >= TOTAL_H + 1 then
      fn.winrestview({ topline = 1, leftcol = 0, lnum = active_row, col = left_pad })
    else
      pcall(api.nvim_win_set_cursor, win, { active_row, left_pad })
    end
  end)
end

local function move(delta)
  state.sel = ((state.sel - 1 + delta) % #actions) + 1
  M.render()
end

local function trigger_selected()
  local act = actions[state.sel]
  if act and act.run then
    restore_cursor()
    act.run()
  end
end

local function apply_dashboard_chrome(win)
  if not api.nvim_win_is_valid(win) then
    return
  end
  vim.o.laststatus = 0
  vim.wo[win].number = false
  vim.wo[win].relativenumber = false
  vim.wo[win].signcolumn = "no"
  vim.wo[win].cursorline = false
  vim.wo[win].foldcolumn = "0"
  vim.wo[win].spell = false
  vim.wo[win].list = false
  vim.wo[win].wrap = false
end

local function restore_editor_chrome(win)
  vim.o.laststatus = 3
  if win and api.nvim_win_is_valid(win) and api.nvim_win_get_config(win).relative == "" then
    local b = api.nvim_win_get_buf(win)
    if vim.bo[b].buftype == "" then
      vim.wo[win].number = true
      vim.wo[win].relativenumber = true
      vim.wo[win].signcolumn = "yes"
      vim.wo[win].cursorline = true
      vim.wo[win].list = true
    end
  end
end

function M.open()
  M.apply_highlights()

  local cur_buf = api.nvim_get_current_buf()
  local use_cur = api.nvim_buf_get_name(cur_buf) == ""
    and not vim.bo[cur_buf].modified
    and api.nvim_buf_line_count(cur_buf) <= 1
    and (api.nvim_buf_get_lines(cur_buf, 0, 1, false)[1] or "") == ""

  local buf = use_cur and cur_buf or api.nvim_create_buf(false, true)
  if not use_cur then
    api.nvim_win_set_buf(0, buf)
  end

  state.buf = buf
  state.win = api.nvim_get_current_win()
  state.sel = 1

  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].buflisted = false
  vim.bo[buf].swapfile = false
  vim.bo[buf].filetype = "dashboard"

  apply_dashboard_chrome(state.win)

  local kopts = { buffer = buf, silent = true, nowait = true }
  vim.keymap.set("n", "j", function() move(1) end, kopts)
  vim.keymap.set("n", "k", function() move(-1) end, kopts)
  vim.keymap.set("n", "<Down>", function() move(1) end, kopts)
  vim.keymap.set("n", "<Up>", function() move(-1) end, kopts)
  vim.keymap.set("n", "<C-j>", function() move(1) end, kopts)
  vim.keymap.set("n", "<C-k>", function() move(1) end, kopts)
  vim.keymap.set("n", "<C-n>", function() move(1) end, kopts)
  vim.keymap.set("n", "<C-p>", function() move(1) end, kopts)
  vim.keymap.set("n", "<CR>", trigger_selected, kopts)
  vim.keymap.set("n", "l", trigger_selected, kopts)
  vim.keymap.set("n", "gg", function()
    state.sel = 1
    M.render()
  end, kopts)
  vim.keymap.set("n", "G", function()
    state.sel = #actions
    M.render()
  end, kopts)

  for _, skey in ipairs({
    "<ScrollWheelUp>", "<ScrollWheelDown>",
    "<S-ScrollWheelUp>", "<S-ScrollWheelDown>",
    "<C-ScrollWheelUp>", "<C-ScrollWheelDown>",
    "<ScrollWheelLeft>", "<ScrollWheelRight>",
    "<LeftMouse>", "<2-LeftMouse>", "<RightMouse>",
    "<C-e>", "<C-y>", "<C-d>", "<C-u>", "<C-f>", "<C-b>",
    "<PageUp>", "<PageDown>", "zt", "zz", "zb",
  }) do
    vim.keymap.set({ "n", "v" }, skey, "<Nop>", kopts)
  end

  for idx, act in ipairs(actions) do
    vim.keymap.set("n", act.key, function()
      state.sel = idx
      trigger_selected()
    end, kopts)
  end
  vim.keymap.set("n", "n", function()
    restore_cursor()
    vim.cmd("enew")
  end, kopts)
  vim.keymap.set("n", "t", function()
    restore_cursor()
    require("core.tools").show()
  end, kopts)
  vim.keymap.set("n", "<C-w>v", function()
    restore_cursor()
    vim.cmd("enew | vnew")
  end, kopts)
  vim.keymap.set("n", "<C-w>s", function()
    restore_cursor()
    vim.cmd("enew | new")
  end, kopts)

  hide_cursor()
  M.render()

  local cwd = vim.uv.cwd()
  if cwd then
    vim.system({ "git", "-C", cwd, "rev-parse", "--abbrev-ref", "HEAD" }, { text = true }, function(res)
      if res.code == 0 and res.stdout then
        vim.schedule(function()
          state.branch = vim.trim(res.stdout)
          if api.nvim_buf_is_valid(buf) then
            vim.b[buf].git_branch = state.branch
            M.render()
          end
        end)
      end
    end)
  end
end

function M.setup()
  M.apply_highlights()
  local aug = api.nvim_create_augroup("core_dashboard", { clear = true })

  api.nvim_create_autocmd("ColorScheme", {
    group = aug,
    callback = function()
      M.apply_highlights()
      M.render()
    end,
  })

  api.nvim_create_autocmd("StdinReadPre", {
    group = aug,
    once = true,
    callback = function()
      state.stdin_read = true
    end,
  })

  api.nvim_create_autocmd("UIEnter", {
    group = aug,
    once = true,
    callback = function()
      if _G._nvim_start_hrtime then
        state.boot_ms = (vim.uv.hrtime() - _G._nvim_start_hrtime) / 1e6
      end
      if fn.argc(-1) == 0 and not state.stdin_read then
        local b = api.nvim_get_current_buf()
        if api.nvim_buf_get_name(b) == "" and vim.bo[b].filetype == "" then
          M.open()
        end
      end
    end,
  })

  api.nvim_create_autocmd("VimResized", {
    group = aug,
    callback = function()
      if api.nvim_buf_is_valid(state.buf) then
        M.render()
      end
    end,
  })

  api.nvim_create_autocmd("WinScrolled", {
    group = aug,
    callback = function()
      if not api.nvim_buf_is_valid(state.buf) then
        return
      end
      local w = fn.bufwinid(state.buf)
      if w ~= -1 and api.nvim_win_is_valid(w) then
        local wh = api.nvim_win_get_height(w)
        local ww = api.nvim_win_get_width(w)
        local spec = select_tier(ww, wh)
        if wh >= spec.h + 1 then
          api.nvim_win_call(w, function()
            local view = fn.winsaveview()
            if view.topline ~= 1 or view.leftcol ~= 0 then
              fn.winrestview({ topline = 1, leftcol = 0 })
            end
          end)
        end
      end
    end,
  })

  api.nvim_create_autocmd({ "BufEnter", "BufWinEnter", "WinEnter", "CmdlineLeave" }, {
    group = aug,
    callback = function()
      local cur_win = api.nvim_get_current_win()
      local is_float = api.nvim_win_get_config(cur_win).relative ~= ""
      local cur_buf = api.nvim_get_current_buf()

      if cur_buf == state.buf and api.nvim_buf_is_valid(state.buf) then
        apply_dashboard_chrome(cur_win)
        vim.schedule(function()
          if api.nvim_get_current_buf() == state.buf then
            hide_cursor()
            M.render()
          end
        end)
      elseif
        not is_float
        and vim.bo[cur_buf].filetype ~= "dashboard"
        and vim.bo[cur_buf].filetype ~= "explorer_backdrop"
        and vim.bo[cur_buf].filetype ~= "image"
      then
        restore_cursor()
        restore_editor_chrome(cur_win)
      end
    end,
  })

  api.nvim_create_autocmd({ "BufLeave", "WinLeave", "CmdlineEnter", "VimLeavePre" }, {
    group = aug,
    callback = function()
      restore_cursor()
    end,
  })

  api.nvim_create_user_command("Dashboard", M.open, { desc = "Open Neovim Dashboard" })
  vim.keymap.set("n", "<leader>;", M.open, { desc = "Open Dashboard" })
end

return M
