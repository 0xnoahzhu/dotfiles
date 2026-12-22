-- =============================================================================
-- Native 2:V3 Centered Floating Dual-Column Explorer + Input Modal + Lazygit
-- =============================================================================
-- Design 2:V3:
--   - Zero permanent sidebar stealing editor width!
--   - `<Space>e` or `-` pops up a centered two-column Miller/Finder floating card:
--       Header: `[ DIR ] ~/GitHub/dotfiles/src          a:new r:ren d:del H:dots`
--       Left pane (#141420): Parent directory entries (current folder highlighted)
--       Right pane (#181825): Active directory entries (`▌` selection + git status)
--   - Opening a file closes the floating card immediately.

local M = {}

local icons = require("core.icons")
local theme = require("core.theme")
local ns = vim.api.nvim_create_namespace("core_explorer")
local modal_ns = vim.api.nvim_create_namespace("core_modal")

function M.apply_highlights()
  local c = theme.palette
  local hl = function(name, val)
    vim.api.nvim_set_hl(0, name, val)
  end
  hl("ExplorerParentBg", { fg = c.overlay2, bg = c.deep })
  hl("ExplorerParentActive", { fg = c.text, bg = c.surface0, bold = true })
  hl("ExplorerMainBg", { fg = c.text, bg = c.mantle })
  hl("ExplorerSel", { bg = c.surface0, bold = true })
  hl("ExplorerDir", { fg = c.blue, bold = true })
  hl("ExplorerGitMod", { fg = c.peach, bold = true })
  hl("ExplorerGitAdd", { fg = c.green, bold = true })
  hl("ExplorerGitNew", { fg = c.blue, bold = true })
  hl("ExplorerGitDel", { fg = c.red, bold = true })
  hl("ModalKeyGreen", { fg = c.green, bg = c.surface1, bold = true })
  hl("ModalKeyBlue", { fg = c.blue, bg = c.surface1, bold = true })
  hl("ModalKeyRed", { fg = c.red, bg = c.surface1, bold = true })
  hl("ModalFooterBg", { fg = c.subtext1, bg = c.surface0 })
  hl("ExplorerHideCursor", { blend = 100, nocombine = true })
end

local function make_buf()
  local b = vim.api.nvim_create_buf(false, true)
  vim.bo[b].buftype = "nofile"
  vim.bo[b].bufhidden = "wipe"
  vim.bo[b].swapfile = false
  vim.bo[b].undolevels = -1
  return b
end

-- =============================================================================
-- Centered 3-Band Input Modal (Powers Explorer Create/Rename/Delete & LSP Rename)
-- =============================================================================

local active_modal = nil

local function close_modal()
  local m = active_modal
  if not m then
    return
  end
  active_modal = nil
  vim.cmd("stopinsert")
  for _, w in ipairs(m.wins) do
    if w and vim.api.nvim_win_is_valid(w) then
      pcall(vim.api.nvim_win_close, w, true)
    end
  end
  for _, b in ipairs(m.bufs) do
    if b and vim.api.nvim_buf_is_valid(b) then
      pcall(vim.api.nvim_buf_delete, b, { force = true })
    end
  end
  if m.origin_win and vim.api.nvim_win_is_valid(m.origin_win) then
    pcall(vim.api.nvim_set_current_win, m.origin_win)
  end
end

function M.prompt_input(opts, on_confirm)
  close_modal()
  M.apply_highlights()
  require("core.picker").apply_highlights()

  local origin_win = vim.api.nvim_get_current_win()
  local W = math.min(52, math.max(38, vim.o.columns - 8))
  local row = math.max(2, math.floor((vim.o.lines - 3) / 2) - 1)
  local col = math.max(0, math.floor((vim.o.columns - W) / 2))

  local hdr_buf, inp_buf, ftr_buf = make_buf(), make_buf(), make_buf()
  local base = { style = "minimal", relative = "editor", border = "none", zindex = 220 }

  local hdr_win = vim.api.nvim_open_win(hdr_buf, false, vim.tbl_extend("force", base, {
    row = row, col = col, width = W, height = 1, focusable = false,
  }))
  vim.wo[hdr_win].winhl = "Normal:PickerHeaderBg"

  local inp_win = vim.api.nvim_open_win(inp_buf, true, vim.tbl_extend("force", base, {
    row = row + 1, col = col, width = W, height = 1, focusable = true,
  }))
  vim.wo[inp_win].winhl = "Normal:PickerInputBg"

  local ftr_win = vim.api.nvim_open_win(ftr_buf, false, vim.tbl_extend("force", base, {
    row = row + 2, col = col, width = W, height = 1, focusable = false,
  }))
  vim.wo[ftr_win].winhl = "Normal:ModalFooterBg"

  local badge = " " .. (opts.badge or "INPUT") .. " "
  local title = " " .. (opts.title or "EDIT") .. " "
  vim.api.nvim_buf_set_lines(hdr_buf, 0, -1, false, { badge .. title })
  vim.bo[hdr_buf].modifiable = false
  vim.api.nvim_buf_set_extmark(hdr_buf, modal_ns, 0, 0, {
    end_col = #badge,
    hl_group = opts.badge_hl or "PickerBadgeGreen",
  })
  if opts.context and opts.context ~= "" then
    vim.api.nvim_buf_set_extmark(hdr_buf, modal_ns, 0, 0, {
      virt_text = { { opts.context .. "  ", "PickerSub" } },
      virt_text_pos = "right_align",
    })
  end

  vim.api.nvim_buf_set_lines(inp_buf, 0, -1, false, { opts.default or "" })

  local function decorate_input()
    if not vim.api.nvim_buf_is_valid(inp_buf) then
      return
    end
    vim.api.nvim_buf_clear_namespace(inp_buf, modal_ns, 0, -1)
    vim.api.nvim_buf_set_extmark(inp_buf, modal_ns, 0, 0, {
      virt_text = { { "▌ ❯ ", "PickerPromptPrefix" } },
      virt_text_pos = "inline",
      right_gravity = false,
    })
    local cur_txt = vim.api.nvim_buf_get_lines(inp_buf, 0, 1, false)[1] or ""
    if cur_txt == "" and opts.placeholder then
      vim.api.nvim_buf_set_extmark(inp_buf, modal_ns, 0, 0, {
        virt_text = { { opts.placeholder, "PickerGhost" } },
        virt_text_pos = "inline",
        right_gravity = true,
      })
    end
  end
  decorate_input()

  local ftr_txt = "   ↵  save    ^U  clear    Esc  cancel"
  vim.api.nvim_buf_set_lines(ftr_buf, 0, -1, false, { ftr_txt })
  vim.bo[ftr_buf].modifiable = false
  local p_enter = ftr_txt:find("↵")
  if p_enter then
    vim.api.nvim_buf_set_extmark(ftr_buf, modal_ns, 0, p_enter - 2, { end_col = p_enter + #"↵", hl_group = "ModalKeyGreen" })
  end
  local p_cu = ftr_txt:find("%^U")
  if p_cu then
    vim.api.nvim_buf_set_extmark(ftr_buf, modal_ns, 0, p_cu - 2, { end_col = p_cu + 2, hl_group = "ModalKeyBlue" })
  end
  local p_esc = ftr_txt:find("Esc")
  if p_esc then
    vim.api.nvim_buf_set_extmark(ftr_buf, modal_ns, 0, p_esc - 2, { end_col = p_esc + 3, hl_group = "ModalKeyRed" })
  end

  active_modal = {
    origin_win = origin_win,
    wins = { hdr_win, inp_win, ftr_win },
    bufs = { hdr_buf, inp_buf, ftr_buf },
  }

  local kopts = { buffer = inp_buf, silent = true, nowait = true }
  vim.keymap.set({ "i", "n" }, "<CR>", function()
    local val = vim.api.nvim_buf_get_lines(inp_buf, 0, 1, false)[1] or ""
    close_modal()
    on_confirm(val)
  end, kopts)
  vim.keymap.set({ "i", "n" }, "<Esc>", function()
    close_modal()
    on_confirm(nil)
  end, kopts)
  vim.keymap.set({ "i", "n" }, "<C-c>", function()
    close_modal()
    on_confirm(nil)
  end, kopts)
  vim.keymap.set({ "i", "n" }, "<C-u>", function()
    vim.api.nvim_buf_set_lines(inp_buf, 0, -1, false, { "" })
    decorate_input()
  end, kopts)
  for _, key in ipairs({ "<C-h>", "<C-j>", "<C-k>", "<C-l>", "<C-w>" }) do
    vim.keymap.set("n", key, "<Nop>", kopts)
  end

  local this_modal = active_modal
  vim.api.nvim_create_autocmd("WinLeave", {
    buffer = inp_buf,
    callback = function()
      vim.schedule(function()
        if active_modal == this_modal and vim.api.nvim_win_is_valid(inp_win) then
          pcall(vim.api.nvim_set_current_win, inp_win)
        end
      end)
    end,
  })

  vim.api.nvim_create_autocmd({ "TextChangedI", "TextChanged" }, {
    buffer = inp_buf,
    callback = decorate_input,
  })
  vim.cmd("startinsert!")
end

-- =============================================================================
-- 2:V3 Centered Dual-Column Floating Directory Card
-- =============================================================================

local saved_guicursor = nil

local function hide_hardware_cursor()
  if not saved_guicursor then
    local cur = vim.o.guicursor
    if cur and cur ~= "" and not cur:find("HideCursor", 1, true) then
      saved_guicursor = cur
    else
      saved_guicursor = "n-v-c-sm:block,i-ci-ve:ver25,r-cr-o:hor20"
    end
  end
  vim.api.nvim_set_hl(0, "ExplorerHideCursor", { blend = 100, nocombine = true })
  vim.o.guicursor = "a:ExplorerHideCursor"
end

local function restore_hardware_cursor()
  if saved_guicursor then
    vim.o.guicursor = saved_guicursor
    saved_guicursor = nil
  end
end

local card = {
  open = false,
  origin_win = nil,
  dir = nil,
  show_hidden = true,
  entries = {},
  parent_entries = {},
  sel = 1,
  scroll = 1,
  git_map = {},
  git_root = nil,
  hdr_buf = nil,
  par_buf = nil,
  main_buf = nil,
  hdr_win = nil,
  par_win = nil,
  main_win = nil,
}

local always_ignore = {
  [".git"] = true,
  [".DS_Store"] = true,
}

local function scan_dir(dir, show_hidden)
  local handle = vim.uv.fs_scandir(dir)
  if not handle then
    return {}
  end
  local dirs, files = {}, {}
  while true do
    local name, ftype = vim.uv.fs_scandir_next(handle)
    if not name then
      break
    end
    if not always_ignore[name] and (show_hidden or name:sub(1, 1) ~= ".") then
      local full = (dir == "/" and "" or dir) .. "/" .. name
      if not ftype or ftype == "link" then
        local st = vim.uv.fs_stat(full)
        ftype = st and st.type or "file"
      end
      local is_dir = (ftype == "directory")
      local item = { name = name, path = full, is_dir = is_dir }
      if is_dir then
        dirs[#dirs + 1] = item
      else
        files[#files + 1] = item
      end
    end
  end
  local cmp = function(a, b) return a.name:lower() < b.name:lower() end
  table.sort(dirs, cmp)
  table.sort(files, cmp)
  vim.list_extend(dirs, files)
  return dirs
end

local function refresh_git(dir, cb)
  vim.system({ "git", "rev-parse", "--show-toplevel" }, { cwd = dir, text = true }, function(r0)
    if r0.code ~= 0 or not r0.stdout then
      vim.schedule(function()
        card.git_map = {}
        if cb then cb() end
      end)
      return
    end
    local root = vim.trim(r0.stdout)
    vim.system({ "git", "status", "--porcelain", "-uall" }, { cwd = root, text = true }, function(out)
      local gmap = {}
      if out.code == 0 and out.stdout then
        for line in out.stdout:gmatch("[^\r\n]+") do
          local xy = line:sub(1, 2)
          local rel = line:sub(4):gsub('^"(.*)"$', "%1")
          local arrow = rel:find(" -> ", 1, true)
          if arrow then rel = rel:sub(arrow + 4) end
          local full = root .. "/" .. rel
          local sym, hl_g = "●", "ExplorerGitMod"
          if xy == "??" then
            sym, hl_g = "+", "ExplorerGitNew"
          elseif xy:find("D") then
            sym, hl_g = "−", "ExplorerGitDel"
          elseif xy:sub(1, 1) ~= " " and xy:sub(2, 2) == " " then
            sym, hl_g = "✓", "ExplorerGitAdd"
          end
          gmap[full] = { sym, hl_g }
          local p = vim.fs.dirname(full)
          while p and #p >= #root and p ~= root do
            if not gmap[p] then gmap[p] = { "●", "ExplorerGitMod" } end
            p = vim.fs.dirname(p)
          end
        end
      end
      vim.schedule(function()
        card.git_root = root
        card.git_map = gmap
        if cb then cb() end
      end)
    end)
  end)
end

local function render_card()
  if not card.open or not vim.api.nvim_buf_is_valid(card.main_buf) then
    return
  end

  -- 1. Header Band
  local short_dir = vim.fn.fnamemodify(card.dir, ":~")
  local badge = " DIR "
  local hdr_line = badge .. " " .. short_dir
  vim.bo[card.hdr_buf].modifiable = true
  vim.api.nvim_buf_set_lines(card.hdr_buf, 0, -1, false, { hdr_line })
  vim.bo[card.hdr_buf].modifiable = false
  vim.api.nvim_buf_clear_namespace(card.hdr_buf, ns, 0, -1)
  vim.api.nvim_buf_set_extmark(card.hdr_buf, ns, 0, 0, {
    end_col = #badge,
    hl_group = "PickerBadgeGreen",
  })
  local hint = (card.show_hidden and ".* " or "") .. "a:new r:ren d:del  "
  vim.api.nvim_buf_set_extmark(card.hdr_buf, ns, 0, 0, {
    virt_text = { { hint, "PickerSub" } },
    virt_text_pos = "right_align",
  })

  -- 2. Left Parent Column (#141420)
  local p_lines, p_active_row = {}, nil
  local cur_base = vim.fs.basename(card.dir)
  for idx, entry in ipairs(card.parent_entries) do
    local label = entry.is_dir and (entry.name .. "/") or entry.name
    p_lines[idx] = "  " .. label
    if entry.name == cur_base then
      p_active_row = idx
    end
  end
  if #p_lines == 0 then
    p_lines[1] = "  /"
  end
  vim.bo[card.par_buf].modifiable = true
  vim.api.nvim_buf_set_lines(card.par_buf, 0, -1, false, p_lines)
  vim.bo[card.par_buf].modifiable = false
  vim.api.nvim_buf_clear_namespace(card.par_buf, ns, 0, -1)
  if p_active_row then
    vim.api.nvim_buf_set_extmark(card.par_buf, ns, p_active_row - 1, 0, {
      line_hl_group = "ExplorerParentActive",
    })
    if vim.api.nvim_win_is_valid(card.par_win) then
      pcall(vim.api.nvim_win_set_cursor, card.par_win, { p_active_row, 0 })
    end
  end

  -- 3. Right Active Directory Column (#181825)
  local total = #card.entries
  card.sel = total == 0 and 0 or math.max(1, math.min(card.sel, total))
  local h = vim.api.nvim_win_get_height(card.main_win)
  if card.sel == 0 then
    card.scroll = 1
  elseif card.sel < card.scroll then
    card.scroll = card.sel
  elseif card.sel >= card.scroll + h then
    card.scroll = card.sel - h + 1
  end

  local m_lines, m_marks = {}, {}
  if total == 0 then
    m_lines[1] = "   (empty directory)"
    m_marks[1] = { empty = true }
  else
    local last = math.min(total, card.scroll + h - 1)
    for idx = card.scroll, last do
      local e = card.entries[idx]
      local is_sel = (idx == card.sel)
      local bar = is_sel and "▌ " or "  "
      local ic, ic_hl
      if e.is_dir then
        ic, ic_hl = icons.dir(false)
      else
        ic, ic_hl = icons.file(e.name)
      end
      local name_txt = e.is_dir and (e.name .. "/") or e.name
      local prefix = bar .. " " .. ic
      m_lines[#m_lines + 1] = prefix .. name_txt
      m_marks[#m_marks + 1] = {
        entry = e,
        is_sel = is_sel,
        bar_end = #bar,
        ic_start = #bar + 1,
        ic_end = #prefix,
        ic_hl = ic_hl,
        name_end = #prefix + #name_txt,
      }
    end
  end

  vim.bo[card.main_buf].modifiable = true
  vim.api.nvim_buf_set_lines(card.main_buf, 0, -1, false, m_lines)
  vim.bo[card.main_buf].modifiable = false
  vim.api.nvim_buf_clear_namespace(card.main_buf, ns, 0, -1)

  local sel_vis_row = 1
  for row_i, m in ipairs(m_marks) do
    local l0 = row_i - 1
    if m.empty then
      vim.api.nvim_buf_set_extmark(card.main_buf, ns, l0, 0, {
        end_col = #m_lines[row_i],
        hl_group = "PickerMuted",
      })
    else
      if m.is_sel then
        sel_vis_row = row_i
        vim.api.nvim_buf_set_extmark(card.main_buf, ns, l0, 0, { line_hl_group = "ExplorerSel", priority = 90 })
        vim.api.nvim_buf_set_extmark(card.main_buf, ns, l0, 0, { end_col = m.bar_end, hl_group = "PickerBarGreen", priority = 120 })
      end
      vim.api.nvim_buf_set_extmark(card.main_buf, ns, l0, m.ic_start, {
        end_col = m.ic_end,
        hl_group = m.ic_hl,
        priority = 110,
      })
      if m.entry.is_dir then
        vim.api.nvim_buf_set_extmark(card.main_buf, ns, l0, m.ic_end, {
          end_col = m.name_end,
          hl_group = "ExplorerDir",
          priority = 110,
        })
      end
      local gs = card.git_map[m.entry.path]
      if gs then
        vim.api.nvim_buf_set_extmark(card.main_buf, ns, l0, 0, {
          virt_text = { { gs[1] .. "  ", gs[2] } },
          virt_text_pos = "right_align",
          priority = 100,
        })
      end
    end
  end

  if vim.api.nvim_win_is_valid(card.main_win) then
    vim.api.nvim_win_call(card.main_win, function()
      vim.fn.winrestview({ topline = 1, leftcol = 0, lnum = sel_vis_row, col = 0 })
    end)
  end
end

local function load_dir(dir, select_name)
  card.dir = vim.fs.normalize(dir)
  card.entries = scan_dir(card.dir, card.show_hidden)
  local parent = vim.fs.dirname(card.dir)
  card.parent_entries = (parent and parent ~= card.dir) and scan_dir(parent, card.show_hidden) or {}
  card.sel = #card.entries > 0 and 1 or 0
  card.scroll = 1
  if select_name and select_name ~= "" then
    for idx, e in ipairs(card.entries) do
      if e.name == select_name then
        card.sel = idx
        break
      end
    end
  end
  render_card()
  refresh_git(card.dir, render_card)
end

function M.close(opts)
  opts = opts or {}
  if not card.open then
    return
  end
  card.open = false
  restore_hardware_cursor()
  for _, w in ipairs({ card.hdr_win, card.par_win, card.main_win }) do
    if w and vim.api.nvim_win_is_valid(w) then
      pcall(vim.api.nvim_win_close, w, true)
    end
  end
  for _, b in ipairs({ card.hdr_buf, card.par_buf, card.main_buf }) do
    if b and vim.api.nvim_buf_is_valid(b) then
      pcall(vim.api.nvim_buf_delete, b, { force = true })
    end
  end
  local ow = card.origin_win
  if ow and vim.api.nvim_win_is_valid(ow) then
    pcall(vim.api.nvim_set_current_win, ow)
    if not opts.keep_backdrop and not opts.opening_file then
      local ob = vim.api.nvim_win_get_buf(ow)
      if vim.api.nvim_buf_is_valid(ob) and vim.bo[ob].filetype == "explorer_backdrop" then
        require("core.dashboard").open()
      end
    end
  end
end

function M.open(reveal_file)
  if card.open then
    M.close({ keep_backdrop = true })
  end
  M.apply_highlights()
  require("core.picker").apply_highlights()

  local origin_win = vim.api.nvim_get_current_win()
  local target_file = reveal_file or vim.api.nvim_buf_get_name(0)
  local start_dir, start_name
  local st = (target_file and target_file ~= "") and vim.uv.fs_stat(target_file) or nil
  if st then
    if st.type == "directory" then
      start_dir = target_file
    else
      start_dir = vim.fs.dirname(target_file)
      start_name = vim.fs.basename(target_file)
    end
  else
    start_dir = card.dir or vim.uv.cwd()
  end

  local cols = vim.o.columns
  local lines = vim.o.lines - vim.o.cmdheight
  local W = math.min(104, math.max(54, math.floor(cols * 0.58)))
  local H = math.min(25, math.max(10, math.floor(lines * 0.58)))
  local PW = math.max(18, math.floor(W * 0.34))
  local MW = W - PW
  local row = math.max(2, math.floor((lines - H) * 0.42))
  local col = math.max(0, math.floor((cols - W) / 2))

  local hdr_buf, par_buf, main_buf = make_buf(), make_buf(), make_buf()
  local base = { style = "minimal", relative = "editor", border = "none", zindex = 160 }

  local hdr_win = vim.api.nvim_open_win(hdr_buf, false, vim.tbl_extend("force", base, {
    row = row, col = col, width = W, height = 1, focusable = false, mouse = false,
  }))
  vim.wo[hdr_win].winhl = "Normal:PickerHeaderBg"

  local par_win = vim.api.nvim_open_win(par_buf, false, vim.tbl_extend("force", base, {
    row = row + 1, col = col, width = PW, height = H - 1, focusable = false, mouse = false,
  }))
  vim.wo[par_win].winhl = "Normal:ExplorerParentBg"

  local main_win = vim.api.nvim_open_win(main_buf, true, vim.tbl_extend("force", base, {
    row = row + 1, col = col + PW, width = MW, height = H - 1, focusable = true,
  }))
  vim.wo[main_win].winhl = "Normal:ExplorerMainBg"

  card.open = true
  card.origin_win = origin_win
  card.hdr_buf, card.par_buf, card.main_buf = hdr_buf, par_buf, main_buf
  card.hdr_win, card.par_win, card.main_win = hdr_win, par_win, main_win
  hide_hardware_cursor()

  -- Strict modal focus lock: cursor cannot escape Explorer while it is open
  vim.api.nvim_create_autocmd("WinLeave", {
    buffer = main_buf,
    callback = function()
      vim.schedule(function()
        if card.open and card.main_win == main_win and vim.api.nvim_win_is_valid(main_win) then
          if vim.api.nvim_get_current_win() ~= main_win then
            pcall(vim.api.nvim_set_current_win, main_win)
          end
        end
      end)
    end,
  })

  local function move(delta)
    local n = #card.entries
    if n == 0 then return end
    card.sel = ((card.sel - 1 + delta) % n) + 1
    render_card()
  end

  local function enter_or_open(split_cmd)
    local e = card.entries[card.sel]
    if not e then return end
    if e.is_dir then
      load_dir(e.path, nil)
      return
    end
    local fpath = e.path
    local ow = card.origin_win
    local on_backdrop = ow
      and vim.api.nvim_win_is_valid(ow)
      and vim.bo[vim.api.nvim_win_get_buf(ow)].filetype == "explorer_backdrop"
    M.close({ opening_file = true })
    if split_cmd and not on_backdrop then
      vim.cmd(split_cmd .. " " .. vim.fn.fnameescape(fpath))
    else
      vim.cmd("edit " .. vim.fn.fnameescape(fpath))
    end
  end

  local function step_up()
    local parent = vim.fs.dirname(card.dir)
    if parent and parent ~= card.dir then
      local prev_name = vim.fs.basename(card.dir)
      load_dir(parent, prev_name)
    end
  end

  local function bmap(lhs, fn, desc)
    vim.keymap.set("n", lhs, fn, { buffer = main_buf, silent = true, nowait = true, desc = "Explorer: " .. desc })
  end

  bmap("j", function() move(1) end, "Down")
  bmap("k", function() move(-1) end, "Up")
  bmap("<Down>", function() move(1) end, "Down")
  bmap("<Up>", function() move(-1) end, "Up")
  bmap("<C-n>", function() move(1) end, "Down")
  bmap("<C-p>", function() move(-1) end, "Up")
  bmap("<C-j>", function() move(1) end, "Down")
  bmap("<C-k>", function() move(-1) end, "Up")
  bmap("<C-l>", function() enter_or_open(nil) end, "Enter / Open")
  bmap("<C-h>", step_up, "Parent directory")
  bmap("<C-w>", "<Nop>", "Lock window focus")
  bmap("<ScrollWheelUp>", function() move(-1) end, "Scroll up")
  bmap("<ScrollWheelDown>", function() move(1) end, "Scroll down")
  for _, sk in ipairs({ "<ScrollWheelLeft>", "<ScrollWheelRight>", "<C-e>", "<C-y>", "zt", "zz", "zb" }) do
    bmap(sk, "<Nop>", "Lock viewport")
  end
  bmap("l", function() enter_or_open(nil) end, "Enter / Open")
  bmap("<Right>", function() enter_or_open(nil) end, "Enter / Open")
  bmap("<CR>", function() enter_or_open(nil) end, "Enter / Open")
  bmap("v", function() enter_or_open("vsplit") end, "Open vsplit")
  bmap("s", function() enter_or_open("split") end, "Open split")
  bmap("h", step_up, "Parent directory")
  bmap("<Left>", step_up, "Parent directory")
  bmap("<BS>", step_up, "Parent directory")
  bmap("-", step_up, "Parent directory")
  bmap("q", function() M.close() end, "Close")
  bmap("<Esc>", function() M.close() end, "Close")
  bmap("<leader>e", function() M.close() end, "Close")
  bmap("H", function()
    card.show_hidden = not card.show_hidden
    local cur = card.entries[card.sel]
    load_dir(card.dir, cur and cur.name or nil)
  end, "Toggle dotfiles")
  bmap("R", function()
    local cur = card.entries[card.sel]
    load_dir(card.dir, cur and cur.name or nil)
  end, "Refresh")
  bmap("y", function()
    local e = card.entries[card.sel]
    if e then
      local rel = vim.fn.fnamemodify(e.path, ":~:.")
      vim.fn.setreg("+", rel)
      vim.notify("Copied: " .. rel)
    end
  end, "Copy relative path")
  bmap("Y", function()
    local e = card.entries[card.sel]
    if e then
      vim.fn.setreg("+", e.path)
      vim.notify("Copied: " .. e.path)
    end
  end, "Copy absolute path")

  bmap("a", function()
    local base_dir = card.dir or vim.uv.cwd() or "."
    M.close({ keep_backdrop = true })
    M.prompt_input({
      badge = "NEW",
      badge_hl = "PickerBadgeGreen",
      title = "CREATE FILE / DIR",
      context = vim.fn.fnamemodify(base_dir, ":~"),
      placeholder = "filename or folder/…",
    }, function(val)
      local created_name
      if val and vim.trim(val) ~= "" then
        local clean = vim.trim(val)
        local target = base_dir .. "/" .. clean
        if clean:sub(-1) == "/" then
          vim.fn.mkdir(target, "p")
        else
          vim.fn.mkdir(vim.fs.dirname(target), "p")
          if not vim.uv.fs_stat(target) then
            local fd = vim.uv.fs_open(target, "w", 420)
            if fd then vim.uv.fs_close(fd) end
          end
        end
        created_name = clean:match("^([^/]+)")
      end
      card.dir = base_dir
      M.open(created_name and (base_dir .. "/" .. created_name) or base_dir)
    end)
  end, "Create")

  bmap("r", function()
    local e = card.entries[card.sel]
    if not e then return end
    local base_dir = card.dir or vim.uv.cwd() or "."
    M.close({ keep_backdrop = true })
    M.prompt_input({
      badge = "RENAME",
      badge_hl = "PickerBadgeBlue",
      title = e.is_dir and "DIRECTORY" or "FILE",
      context = vim.fn.fnamemodify(base_dir, ":~"),
      default = e.name,
    }, function(val)
      local new_name = e.name
      if val and vim.trim(val) ~= "" and vim.trim(val) ~= e.name then
        local dst = base_dir .. "/" .. vim.trim(val)
        local ok, err = vim.uv.fs_rename(e.path, dst)
        if ok then
          new_name = vim.trim(val)
        else
          vim.notify("Rename failed: " .. tostring(err), vim.log.levels.ERROR)
        end
      end
      card.dir = base_dir
      M.open(base_dir .. "/" .. new_name)
    end)
  end, "Rename")

  bmap("d", function()
    local e = card.entries[card.sel]
    if not e then return end
    local base_dir = card.dir
    M.close({ keep_backdrop = true })
    M.prompt_input({
      badge = "DELETE",
      badge_hl = "PickerBadgeRed",
      title = "TYPE 'y' TO TRASH",
      context = e.name,
      placeholder = "y + Enter to move to Trash",
    }, function(val)
      if val and val:lower() == "y" then
        local trash = (vim.uv.os_homedir() or vim.env.HOME) .. "/.Trash"
        if vim.uv.fs_stat(trash) then
          local ok = vim.uv.fs_rename(e.path, trash .. "/" .. e.name .. "-" .. os.time())
          if not ok then vim.fn.delete(e.path, "rf") end
        else
          vim.fn.delete(e.path, "rf")
        end
      end
      card.dir = base_dir
      M.open(base_dir)
    end)
  end, "Trash")

  load_dir(start_dir, start_name)
end

function M.toggle()
  if card.open then
    M.close()
  else
    M.open(vim.api.nvim_buf_get_name(0))
  end
end

-- =============================================================================
-- Fullscreen Lazygit (`<Space>gg`) & Smart Buffer Delete (`<Space>bd`)
-- =============================================================================

function M.lazygit()
  if vim.fn.executable("lazygit") == 0 then
    vim.notify("lazygit is not installed", vim.log.levels.WARN)
    return
  end

  local origin_win = vim.api.nvim_get_current_win()
  local prev_laststatus = vim.o.laststatus
  vim.o.laststatus = 0

  local term_buf = make_buf()
  local term_win = vim.api.nvim_open_win(term_buf, true, {
    style = "minimal",
    relative = "editor",
    border = "none",
    row = 0,
    col = 0,
    width = vim.o.columns,
    height = vim.o.lines,
    focusable = true,
    zindex = 190,
  })
  vim.wo[term_win].winhl = "Normal:Normal,NormalFloat:Normal"

  local resize_aug = vim.api.nvim_create_augroup("core_lazygit_resize", { clear = true })
  vim.api.nvim_create_autocmd("VimResized", {
    group = resize_aug,
    callback = function()
      if vim.api.nvim_win_is_valid(term_win) then
        vim.api.nvim_win_set_config(term_win, {
          relative = "editor",
          row = 0,
          col = 0,
          width = vim.o.columns,
          height = vim.o.lines,
        })
      end
    end,
  })

  vim.fn.jobstart({ "lazygit" }, {
    term = true,
    on_exit = function()
      vim.schedule(function()
        vim.api.nvim_clear_autocmds({ group = resize_aug })
        if vim.api.nvim_win_is_valid(term_win) then
          pcall(vim.api.nvim_win_close, term_win, true)
        end
        if vim.api.nvim_buf_is_valid(term_buf) then
          pcall(vim.api.nvim_buf_delete, term_buf, { force = true })
        end
        if origin_win and vim.api.nvim_win_is_valid(origin_win) then
          pcall(vim.api.nvim_set_current_win, origin_win)
          local b = vim.api.nvim_win_get_buf(origin_win)
          vim.o.laststatus = (vim.bo[b].filetype == "dashboard") and 0 or 3
        else
          vim.o.laststatus = prev_laststatus
        end
        vim.cmd("checktime")
        pcall(function() require("core.git").refresh_all() end)
      end)
    end,
  })
  vim.cmd("startinsert")
end

function M.bufdelete(bufnr)
  bufnr = (bufnr and bufnr ~= 0) and bufnr or vim.api.nvim_get_current_buf()
  if not vim.api.nvim_buf_is_valid(bufnr) then
    return
  end
  if vim.bo[bufnr].modified then
    local choice = vim.fn.confirm("Save changes before closing?", "&Yes\n&No\n&Cancel", 1)
    if choice == 1 then
      vim.cmd("write")
    elseif choice ~= 2 then
      return
    end
  end
  ---@type integer?
  local alt = vim.fn.bufnr("#")
  if alt <= 0 or alt == bufnr or not vim.bo[alt].buflisted then
    alt = nil
    for _, b in ipairs(vim.fn.getbufinfo({ buflisted = 1 })) do
      if b.bufnr ~= bufnr then
        alt = b.bufnr
        break
      end
    end
  end
  for _, w in ipairs(vim.fn.win_findbuf(bufnr)) do
    if alt and vim.api.nvim_buf_is_valid(alt) then
      vim.api.nvim_win_set_buf(w, alt)
    else
      vim.api.nvim_win_call(w, function() vim.cmd("enew") end)
    end
  end
  pcall(vim.api.nvim_buf_delete, bufnr, { force = true })
end

function M.setup()
  M.apply_highlights()
  local aug = vim.api.nvim_create_augroup("core_explorer_hl", { clear = true })
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = aug,
    callback = M.apply_highlights,
  })
  vim.api.nvim_create_autocmd("VimLeavePre", {
    group = aug,
    callback = restore_hardware_cursor,
  })
  vim.api.nvim_create_autocmd("CmdlineEnter", {
    group = aug,
    callback = function()
      if card.open then
        restore_hardware_cursor()
      end
    end,
  })
  vim.api.nvim_create_autocmd("CmdlineLeave", {
    group = aug,
    callback = function()
      if card.open then
        vim.schedule(function()
          if card.open then
            hide_hardware_cursor()
          end
        end)
      end
    end,
  })

  ---@diagnostic disable-next-line: duplicate-set-field
  vim.ui.input = function(opts, on_confirm)
    opts = opts or {}
    local title = ((opts.prompt or "INPUT"):gsub(":%s*$", "")):upper()
    M.prompt_input({
      badge = "EDIT",
      badge_hl = "PickerBadgeGreen",
      title = title ~= "" and title or "RENAME",
      default = opts.default or "",
    }, on_confirm)
  end

  local function hijack_directory_buffer(dir_buf, cd_into)
    if not vim.api.nvim_buf_is_valid(dir_buf) then
      return
    end
    local raw_name = vim.api.nvim_buf_get_name(dir_buf)
    if raw_name == "" or vim.fn.isdirectory(raw_name) ~= 1 then
      return
    end
    local dir = vim.uv.fs_realpath(raw_name) or raw_name
    if cd_into then
      vim.cmd("cd " .. vim.fn.fnameescape(dir))
    end

    local win = vim.fn.bufwinid(dir_buf)
    if win == -1 then
      win = vim.api.nvim_get_current_win()
    end

    -- Check whether another real listed file buffer exists to keep behind Explorer
    ---@type integer?
    local fallback = nil
    local alt = vim.fn.bufnr("#")
    if alt > 0 and alt ~= dir_buf and vim.api.nvim_buf_is_valid(alt) and vim.bo[alt].buflisted and vim.fn.isdirectory(vim.api.nvim_buf_get_name(alt)) == 0 then
      fallback = alt
    else
      for _, b in ipairs(vim.fn.getbufinfo({ buflisted = 1 })) do
        if b.bufnr ~= dir_buf and vim.fn.isdirectory(b.name) == 0 and b.name ~= "" then
          fallback = b.bufnr
          break
        end
      end
    end

    if fallback then
      vim.api.nvim_win_set_buf(win, fallback)
    else
      local backdrop = vim.api.nvim_create_buf(false, true)
      vim.bo[backdrop].buftype = "nofile"
      vim.bo[backdrop].bufhidden = "wipe"
      vim.bo[backdrop].buflisted = false
      vim.bo[backdrop].swapfile = false
      vim.bo[backdrop].modifiable = false
      vim.bo[backdrop].filetype = "explorer_backdrop"
      vim.api.nvim_win_set_buf(win, backdrop)
      vim.o.laststatus = 0
      vim.wo[win].number = false
      vim.wo[win].relativenumber = false
      vim.wo[win].signcolumn = "no"
      vim.wo[win].cursorline = false
      vim.wo[win].foldcolumn = "0"
      vim.wo[win].spell = false
      vim.wo[win].list = false
    end

    pcall(vim.api.nvim_buf_delete, dir_buf, { force = true })
    vim.schedule(function()
      M.open(dir)
    end)
  end

  local startup_dir_handled = false
  if vim.fn.argc(-1) == 1 then
    local arg = tostring(vim.fn.argv(0))
    local st = vim.uv.fs_stat(arg)
    if st and st.type == "directory" then
      startup_dir_handled = true
      vim.api.nvim_create_autocmd("UIEnter", {
        group = aug,
        once = true,
        callback = function()
          hijack_directory_buffer(vim.api.nvim_get_current_buf(), true)
        end,
      })
    end
  end

  vim.api.nvim_create_autocmd("BufEnter", {
    group = aug,
    callback = function(ev)
      if startup_dir_handled and vim.v.vim_did_enter == 0 then
        return
      end
      local name = vim.api.nvim_buf_get_name(ev.buf)
      if name ~= "" and vim.fn.isdirectory(name) == 1 then
        hijack_directory_buffer(ev.buf, false)
      end
    end,
  })
end

return M
