-- =============================================================================
-- Native M1 In-Place Markdown Live Preview with Instant Source Toggle
-- =============================================================================
-- Zero external plugins, zero browser required:
--   - Renders headings, GitHub callouts (`> [!NOTE]`), fenced code cards with
--     language badges, box-drawn aligned pipe tables (`┌─┬─┐`), checkboxes,
--     inline code pills, links, bold/strikethrough, rules, and inline high-res
--     Kitty images (`![alt](./img.png)` / `![[img.png]]`) directly in Neovim.
--   - Anti-conceal: active cursor line (and visual selection) automatically
--     unconceals raw Markdown syntax for effortless zero-jump editing.
--   - Real-time toggle: `<Space>mp` (or `:MarkdownPreview`) switches
--     instantaneously between `M1` Rendered Preview and 100% Raw Markdown
--     source (`<Space>mi` toggles inline images, `<Space>mx` toggles task
--     checkbox on current line).

local M = {}

local api, fn = vim.api, vim.fn
local theme = require("core.theme")
local icons = require("core.icons")

local ns = api.nvim_create_namespace("core_markdown_m1")
local img_ns = api.nvim_create_namespace("core_markdown_images")

local state = {
  enabled = false,
  inline_images = true,
}

local CALLOUTS = {
  NOTE      = { icon = "", label = "NOTE",      bar = "MdCallBlue",   bg = "MdCallBg" },
  INFO      = { icon = "", label = "INFO",      bar = "MdCallBlue",   bg = "MdCallBg" },
  TIP       = { icon = "", label = "TIP",       bar = "MdCallGreen",  bg = "MdCallBg" },
  HINT      = { icon = "", label = "HINT",      bar = "MdCallGreen",  bg = "MdCallBg" },
  SUCCESS   = { icon = "", label = "SUCCESS",   bar = "MdCallGreen",  bg = "MdCallBg" },
  IMPORTANT = { icon = "★", label = "IMPORTANT", bar = "MdCallMauve",  bg = "MdCallBg" },
  TODO      = { icon = "󰄱", label = "TODO",      bar = "MdCallSky",    bg = "MdCallBg" },
  WARNING   = { icon = "", label = "WARNING",   bar = "MdCallYellow", bg = "MdCallBg" },
  CAUTION   = { icon = "", label = "CAUTION",   bar = "MdCallRed",    bg = "MdCallBg" },
  DANGER    = { icon = "", label = "DANGER",    bar = "MdCallRed",    bg = "MdCallBg" },
  BUG       = { icon = "", label = "BUG",       bar = "MdCallRed",    bg = "MdCallBg" },
  QUOTE     = { icon = "", label = "QUOTE",     bar = "MdCallSub",    bg = "MdCallBg" },
}

local function blend_hex(fg_hex, bg_hex, alpha)
  local function parse(h)
    h = (h or "#000000"):gsub("^#", "")
    return tonumber(h:sub(1, 2), 16) or 0, tonumber(h:sub(3, 4), 16) or 0, tonumber(h:sub(5, 6), 16) or 0
  end
  local fr, fg, fb = parse(fg_hex)
  local br, bg, bb = parse(bg_hex)
  local r = math.floor(fr * alpha + br * (1 - alpha) + 0.5)
  local g = math.floor(fg * alpha + bg * (1 - alpha) + 0.5)
  local b = math.floor(fb * alpha + bb * (1 - alpha) + 0.5)
  return string.format("#%02x%02x%02x", r, g, b)
end

function M.apply_highlights()
  local c = theme.palette
  local bfg = c.badge_fg or c.crust
  local hl = function(name, val)
    api.nvim_set_hl(0, name, val)
  end

  local h_cols = { c.sky, c.blue, c.green, c.mauve, c.peach, c.teal }
  for lvl = 1, 6 do
    local col = h_cols[lvl]
    local tint = blend_hex(col, c.base, lvl == 1 and 0.18 or (lvl == 2 and 0.12 or 0.08))
    hl("MdH" .. lvl .. "Bg",  { fg = col, bg = lvl <= 2 and tint or "NONE", bold = true })
    hl("MdH" .. lvl .. "Bar", { fg = col, bg = lvl <= 2 and tint or "NONE", bold = true })
    hl("MdH" .. lvl .. "Tag", { fg = c.overlay1, bg = lvl <= 2 and tint or "NONE" })
  end

  hl("MdCodeBg",      { bg = c.mantle })
  hl("MdCodeHdr",     { fg = c.subtext0, bg = c.mantle, bold = true })
  hl("MdCodeLang",    { fg = c.blue, bg = c.surface0, bold = true })
  hl("MdInlineCode",  { fg = c.teal, bg = c.surface0 })

  hl("MdCallBg",      { bg = c.mantle })
  hl("MdCallBlue",    { fg = c.blue, bg = c.mantle, bold = true })
  hl("MdCallGreen",   { fg = c.green, bg = c.mantle, bold = true })
  hl("MdCallMauve",   { fg = c.mauve, bg = c.mantle, bold = true })
  hl("MdCallSky",     { fg = c.sky, bg = c.mantle, bold = true })
  hl("MdCallYellow",  { fg = c.yellow, bg = c.mantle, bold = true })
  hl("MdCallRed",     { fg = c.red, bg = c.mantle, bold = true })
  hl("MdCallSub",     { fg = c.overlay1, bg = c.mantle, bold = true })
  hl("MdQuoteBar",    { fg = c.surface2, bold = true })

  hl("MdBullet",      { fg = c.blue, bold = true })
  hl("MdCheckTodo",   { fg = c.overlay1, bold = true })
  hl("MdCheckDone",   { fg = c.green, bold = true })
  hl("MdCheckProg",   { fg = c.yellow, bold = true })
  hl("MdDoneText",    { fg = c.overlay1, strikethrough = true })

  hl("MdHr",          { fg = c.surface1 })
  hl("MdTableBorder", { fg = c.surface2 })
  hl("MdTableHdr",    { fg = c.sky, bold = true })
  hl("MdTableCell",   { fg = c.text })

  hl("MdLink",        { fg = c.blue, underline = true })
  hl("MdBold",        { bold = true })
  hl("MdItalic",      { italic = true })
  hl("MdStrike",      { fg = c.overlay1, strikethrough = true })
  hl("MdImgCap",      { fg = c.overlay1, italic = true })
  hl("StlMdPreview",  { fg = bfg, bg = c.green, bold = true })
  hl("StlMdRaw",      { fg = c.subtext0, bg = c.surface0, bold = true })
end

function M.is_enabled(buf)
  buf = (buf and buf ~= 0) and buf or api.nvim_get_current_buf()
  if vim.b[buf].markdown_preview ~= nil then
    return vim.b[buf].markdown_preview == true
  end
  return state.enabled
end

local function split_table_cells(line)
  local inner = vim.trim(line)
  if inner:sub(1, 1) ~= "|" or inner:sub(-1) ~= "|" or #inner < 3 then
    return nil
  end
  inner = inner:sub(2, -2)
  local cells = {}
  for part in (inner .. "|"):gmatch("([^|]*)|") do
    cells[#cells + 1] = vim.trim(part)
  end
  return #cells > 0 and cells or nil
end

local function is_table_sep(cells)
  for _, c in ipairs(cells) do
    if not c:match("^:?%-+:?$") then
      return false
    end
  end
  return true
end

local function pad_cell(s, w)
  -- Strip concealed markdown markers for width estimation
  local clean = s:gsub("%*%*(.-)%*%*", "%1"):gsub("`(.-)`", "%1")
  local dw = fn.strdisplaywidth(clean)
  if dw >= w then
    return clean
  end
  return clean .. string.rep(" ", w - dw)
end

local function decorate_inline_spans(buf, row0, line)
  local code_ranges = {}

  -- 1. Inline code: `code`
  local init = 1
  while true do
    local s, e = line:find("`[^`]+`", init)
    if not s then
      break
    end
    code_ranges[#code_ranges + 1] = { s, e }
    api.nvim_buf_set_extmark(buf, ns, row0, s - 1, { end_col = s, conceal = "", priority = 160 })
    api.nvim_buf_set_extmark(buf, ns, row0, s, { end_col = e - 1, hl_group = "MdInlineCode", priority = 155 })
    api.nvim_buf_set_extmark(buf, ns, row0, e - 1, { end_col = e, conceal = "", priority = 160 })
    init = e + 1
  end

  local function in_code(pos)
    for _, r in ipairs(code_ranges) do
      if pos >= r[1] and pos <= r[2] then
        return true
      end
    end
    return false
  end

  -- 2. Standard Markdown Links: [Label](url) (skip images `![...]`)
  init = 1
  while true do
    local s, e, lbl = line:find("%[([^%]]+)%]%([^%)]+%)", init)
    if not s then
      break
    end
    local is_img = (s > 1 and line:sub(s - 1, s - 1) == "!")
    if not is_img and not in_code(s) then
      local lbl_end = s + #lbl
      api.nvim_buf_set_extmark(buf, ns, row0, s - 1, {
        end_col = s,
        conceal = "",
        virt_text = { { "󰌹 ", "MdLink" } },
        virt_text_pos = "inline",
        priority = 160,
      })
      api.nvim_buf_set_extmark(buf, ns, row0, s, { end_col = lbl_end, hl_group = "MdLink", priority = 155 })
      api.nvim_buf_set_extmark(buf, ns, row0, lbl_end, { end_col = e, conceal = "", priority = 160 })
    end
    init = e + 1
  end

  -- 3. Obsidian Wikilinks: [[Target]] or [[Target|Alias]] (skip `![[...]]`)
  init = 1
  while true do
    local s, e, inner = line:find("%[%[([^%]]+)%]%]", init)
    if not s then
      break
    end
    local is_img = (s > 1 and line:sub(s - 1, s - 1) == "!")
    if not is_img and not in_code(s) then
      local pipe = inner:find("|", 1, true)
      if pipe then
        api.nvim_buf_set_extmark(buf, ns, row0, s - 1, { end_col = s + 1 + pipe, conceal = "", priority = 160 })
        api.nvim_buf_set_extmark(buf, ns, row0, s + 1 + pipe, { end_col = e - 2, hl_group = "MdLink", priority = 155 })
      else
        api.nvim_buf_set_extmark(buf, ns, row0, s - 1, { end_col = s + 1, conceal = "", priority = 160 })
        api.nvim_buf_set_extmark(buf, ns, row0, s + 1, { end_col = e - 2, hl_group = "MdLink", priority = 155 })
      end
      api.nvim_buf_set_extmark(buf, ns, row0, e - 2, { end_col = e, conceal = "", priority = 160 })
    end
    init = e + 1
  end

  -- 4. Bold: **text**
  init = 1
  while true do
    local s, e = line:find("%*%*[^%*]+%*%*", init)
    if not s then
      break
    end
    if not in_code(s) then
      api.nvim_buf_set_extmark(buf, ns, row0, s - 1, { end_col = s + 1, conceal = "", priority = 160 })
      api.nvim_buf_set_extmark(buf, ns, row0, s + 1, { end_col = e - 2, hl_group = "MdBold", priority = 150 })
      api.nvim_buf_set_extmark(buf, ns, row0, e - 2, { end_col = e, conceal = "", priority = 160 })
    end
    init = e + 1
  end

  -- 5. Strikethrough: ~~text~~
  init = 1
  while true do
    local s, e = line:find("~~[^~]+~~", init)
    if not s then
      break
    end
    if not in_code(s) then
      api.nvim_buf_set_extmark(buf, ns, row0, s - 1, { end_col = s + 1, conceal = "", priority = 160 })
      api.nvim_buf_set_extmark(buf, ns, row0, s + 1, { end_col = e - 2, hl_group = "MdStrike", priority = 150 })
      api.nvim_buf_set_extmark(buf, ns, row0, e - 2, { end_col = e, conceal = "", priority = 160 })
    end
    init = e + 1
  end
end

local function resolve_image_path(buf, target)
  target = vim.trim((target or ""):gsub("^<", ""):gsub(">$", ""):gsub('%s+".*"$', ""))
  if target == "" or target:match("^https?://") then
    return nil
  end
  local img_mod = require("core.image")
  if not img_mod.is_image(target) then
    return nil
  end
  local bname = api.nvim_buf_get_name(buf)
  local bdir = bname ~= "" and vim.fs.dirname(bname) or (vim.uv.cwd() or ".")
  local candidates = {
    target:sub(1, 1) == "/" and target or (bdir .. "/" .. target),
    (vim.uv.cwd() or ".") .. "/" .. target,
    bdir .. "/assets/" .. target,
    bdir .. "/attachments/" .. target,
  }
  for _, c in ipairs(candidates) do
    local st = vim.uv.fs_stat(c)
    if st and st.type == "file" then
      return vim.uv.fs_realpath(c) or c
    end
  end
  return nil
end

function M.render_images(buf)
  if not api.nvim_buf_is_valid(buf) then
    return
  end
  api.nvim_buf_clear_namespace(buf, img_ns, 0, -1)
  local img_mod = require("core.image")
  if not img_mod.supported then
    return
  end
  if not M.is_enabled(buf) or not state.inline_images then
    img_mod.clear_inline_buf(buf)
    return
  end

  local win = fn.bufwinid(buf)
  if win == -1 then
    return
  end
  local max_cols = math.max(16, math.min(76, api.nvim_win_get_width(win) - 8))
  local max_rows = 12

  local lines = api.nvim_buf_get_lines(buf, 0, -1, false)
  local in_fence = false
  for i, line in ipairs(lines) do
    if line:match("^%s*```") or line:match("^%s*~~~") then
      in_fence = not in_fence
    elseif not in_fence then
      local alt, target = line:match("!%[([^%]]*)%]%(([^%)]+)%)")
      if not target then
        local wiki = line:match("!%[%[([^%]]+)%]%]")
        if wiki then
          local p = wiki:find("|", 1, true)
          target = p and wiki:sub(1, p - 1) or wiki
          alt = p and wiki:sub(p + 1) or vim.fs.basename(target)
        end
      end
      if target then
        local abs = resolve_image_path(buf, target)
        if abs then
          local entry = img_mod.ensure_inline(buf, abs, max_cols, max_rows, function()
            if api.nvim_buf_is_valid(buf) then
              M.render_images(buf)
            end
          end)
          if entry and entry.ph_rows then
            local vlines = {}
            for r = 1, entry.rows do
              vlines[#vlines + 1] = { { "  " }, { entry.ph_rows[r], entry.hl } }
            end
            local cap = "  󰋩 " .. ((alt and alt ~= "") and (alt .. "  ·  ") or "") .. entry.caption
            vlines[#vlines + 1] = { { cap, "MdImgCap" } }
            api.nvim_buf_set_extmark(buf, img_ns, i - 1, 0, {
              virt_lines = vlines,
              virt_text_hide = false,
            })
          end
        end
      end
    end
  end
end

function M.render(buf)
  buf = (buf and buf ~= 0) and buf or api.nvim_get_current_buf()
  if not api.nvim_buf_is_valid(buf) or vim.bo[buf].filetype ~= "markdown" then
    return
  end

  api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  local win = fn.bufwinid(buf)

  if not M.is_enabled(buf) then
    if win ~= -1 and api.nvim_win_is_valid(win) then
      vim.wo[win].conceallevel = 0
    end
    return
  end

  if win ~= -1 and api.nvim_win_is_valid(win) then
    vim.wo[win].conceallevel = 2
    vim.wo[win].concealcursor = ""
  end

  local cur_lnum = (win ~= -1 and api.nvim_get_current_win() == win) and api.nvim_win_get_cursor(win)[1] or -1
  local mode = fn.mode()
  local raw_min, raw_max = cur_lnum, cur_lnum
  if mode == "v" or mode == "V" or mode == "\22" then
    local v_lnum = fn.line("v")
    raw_min = math.min(cur_lnum, v_lnum)
    raw_max = math.max(cur_lnum, v_lnum)
  end
  local function is_raw_line(lnum)
    return lnum >= raw_min and lnum <= raw_max
  end

  local win_w = (win ~= -1 and api.nvim_win_is_valid(win)) and api.nvim_win_get_width(win) or 80
  local lines = api.nvim_buf_get_lines(buf, 0, -1, false)
  local n_lines = #lines

  -- Pre-detect pipe table blocks (`| ... |` with separator row)
  local table_map = {}
  local idx = 1
  while idx <= n_lines do
    local c1 = split_table_cells(lines[idx])
    local c2 = (idx + 1 <= n_lines) and split_table_cells(lines[idx + 1]) or nil
    if c1 and c2 and #c1 == #c2 and is_table_sep(c2) then
      local tbl_rows = { { lnum = idx, cells = c1, kind = "hdr" }, { lnum = idx + 1, cells = c2, kind = "sep" } }
      local ncols = #c1
      local col_w = {}
      for c = 1, ncols do
        col_w[c] = math.max(3, fn.strdisplaywidth(c1[c]:gsub("%*%*(.-)%*%*", "%1"):gsub("`(.-)`", "%1")))
      end
      local j = idx + 2
      while j <= n_lines do
        local cj = split_table_cells(lines[j])
        if not cj then
          break
        end
        for c = 1, ncols do
          local cell = cj[c] or ""
          cj[c] = cell
          local dw = fn.strdisplaywidth(cell:gsub("%*%*(.-)%*%*", "%1"):gsub("`(.-)`", "%1"))
          if dw > col_w[c] then
            col_w[c] = dw
          end
        end
        tbl_rows[#tbl_rows + 1] = { lnum = j, cells = cj, kind = "row" }
        j = j + 1
      end
      local block = { col_w = col_w, ncols = ncols, first = idx, last = j - 1 }
      for _, tr in ipairs(tbl_rows) do
        tr.block = block
        table_map[tr.lnum] = tr
      end
      idx = j
    else
      idx = idx + 1
    end
  end

  local in_fence = false
  local active_callout = nil

  for lnum = 1, n_lines do
    local row0 = lnum - 1
    local line = lines[lnum]
    local raw = is_raw_line(lnum)

    -- 1. Fenced Code Blocks
    local fence_marker, fence_lang = line:match("^%s*(```+)%s*([%w_%-%.]*).*$")
    if not fence_marker then
      fence_marker, fence_lang = line:match("^%s*(~~~+)%s*([%w_%-%.]*).*$")
    end
    if fence_marker then
      active_callout = nil
      if not in_fence then
        in_fence = true
        api.nvim_buf_set_extmark(buf, ns, row0, 0, { line_hl_group = "MdCodeBg", priority = 90 })
        if not raw then
          local lang = (fence_lang and fence_lang ~= "") and fence_lang:lower() or "code"
          local ic, _ = icons.file("x." .. lang)
          local badge = " " .. ic .. lang:upper() .. " "
          api.nvim_buf_set_extmark(buf, ns, row0, 0, {
            end_col = #line,
            conceal = "",
            priority = 170,
          })
          -- Neovim 0.13's built-in markdown query sets `conceal_lines` on fence delimiters,
          -- so attach the right-aligned language pill to the first code row inside the card.
          local badge_row = row0
          if (lnum + 1 <= n_lines) and not lines[lnum + 1]:match("^%s*```") and not lines[lnum + 1]:match("^%s*~~~") then
            badge_row = row0 + 1
          end
          api.nvim_buf_set_extmark(buf, ns, badge_row, 0, {
            virt_text = { { badge, "MdCodeLang" } },
            virt_text_pos = "right_align",
            priority = 175,
          })
        end
      else
        in_fence = false
        api.nvim_buf_set_extmark(buf, ns, row0, 0, { line_hl_group = "MdCodeBg", priority = 90 })
        if not raw then
          api.nvim_buf_set_extmark(buf, ns, row0, 0, { end_col = #line, conceal = "", priority = 170 })
        end
      end
    elseif in_fence then
      api.nvim_buf_set_extmark(buf, ns, row0, 0, { line_hl_group = "MdCodeBg", priority = 90 })
    elseif table_map[lnum] then
      -- 2. Pipe Table Row
      active_callout = nil
      local tr = table_map[lnum]
      local blk = tr.block
      if not raw then
        local function build_border(l_ch, m_ch, r_ch)
          local segs = {}
          for c = 1, blk.ncols do
            segs[c] = string.rep("─", blk.col_w[c] + 2)
          end
          return l_ch .. table.concat(segs, m_ch) .. r_ch
        end

        if lnum == blk.first then
          api.nvim_buf_set_extmark(buf, ns, row0, 0, {
            virt_lines_above = true,
            virt_lines = { { { build_border("┌", "┬", "┐"), "MdTableBorder" } } },
          })
        end

        if tr.kind == "sep" then
          api.nvim_buf_set_extmark(buf, ns, row0, 0, {
            end_col = #line,
            conceal = "",
            virt_text = { { build_border("├", "┼", "┤"), "MdTableBorder" } },
            virt_text_pos = "overlay",
            priority = 175,
          })
        else
          local chunks = { { "│", "MdTableBorder" } }
          local cell_hl = tr.kind == "hdr" and "MdTableHdr" or "MdTableCell"
          for c = 1, blk.ncols do
            chunks[#chunks + 1] = { " " .. pad_cell(tr.cells[c] or "", blk.col_w[c]) .. " ", cell_hl }
            chunks[#chunks + 1] = { "│", "MdTableBorder" }
          end
          api.nvim_buf_set_extmark(buf, ns, row0, 0, {
            end_col = #line,
            conceal = "",
            virt_text = chunks,
            virt_text_pos = "overlay",
            priority = 175,
          })
        end

        if lnum == blk.last then
          api.nvim_buf_set_extmark(buf, ns, row0, 0, {
            virt_lines = { { { build_border("└", "┴", "┘"), "MdTableBorder" } } },
          })
        end
      end
    else
      -- 3. Headings (`#` .. `######`)
      local hashes, h_space = line:match("^(#+)([ \t]+)")
      if hashes and #hashes <= 6 then
        active_callout = nil
        local lvl = #hashes
        api.nvim_buf_set_extmark(buf, ns, row0, 0, { line_hl_group = "MdH" .. lvl .. "Bg", priority = 95 })
        if not raw then
          api.nvim_buf_set_extmark(buf, ns, row0, 0, {
            end_col = #hashes + #h_space,
            conceal = "",
            virt_text = { { "▌ ", "MdH" .. lvl .. "Bar" } },
            virt_text_pos = "inline",
            priority = 170,
          })
          api.nvim_buf_set_extmark(buf, ns, row0, 0, {
            virt_text = { { "H" .. lvl .. " ", "MdH" .. lvl .. "Tag" } },
            virt_text_pos = "right_align",
            priority = 160,
          })
          decorate_inline_spans(buf, row0, line)
        end
      elseif line:match("^%s*[%-%*_]%s*[%-%*_]%s*[%-%*_%s]*$") and #vim.trim(line) >= 3 then
        -- 4. Horizontal Rule (`---`, `***`, `___`)
        active_callout = nil
        if not raw then
          api.nvim_buf_set_extmark(buf, ns, row0, 0, {
            end_col = #line,
            conceal = "",
            virt_text = { { string.rep("─", math.max(12, win_w - 6)), "MdHr" } },
            virt_text_pos = "overlay",
            priority = 165,
          })
        end
      elseif line:match("^%s*>") then
        -- 5. GitHub Callouts (`> [!NOTE]`) & Blockquotes (`>`)
        local q_prefix, c_tag = line:match("^(%s*>%s*)%[!(%a+)%]%s*")
        if q_prefix and c_tag then
          local spec = CALLOUTS[c_tag:upper()] or CALLOUTS.NOTE
          active_callout = spec
          api.nvim_buf_set_extmark(buf, ns, row0, 0, { line_hl_group = spec.bg, priority = 92 })
          if not raw then
            local tag_end = #q_prefix + #c_tag + 3
            api.nvim_buf_set_extmark(buf, ns, row0, 0, {
              end_col = math.min(#line, tag_end),
              conceal = "",
              virt_text = { { "▌ " .. spec.icon .. " " .. spec.label .. " ", spec.bar } },
              virt_text_pos = "inline",
              priority = 170,
            })
            decorate_inline_spans(buf, row0, line)
          end
        else
          local qp = line:match("^(%s*>%s?)")
          if active_callout then
            api.nvim_buf_set_extmark(buf, ns, row0, 0, { line_hl_group = active_callout.bg, priority = 92 })
          end
          if not raw and qp then
            api.nvim_buf_set_extmark(buf, ns, row0, 0, {
              end_col = #qp,
              conceal = "",
              virt_text = { { "▌ ", active_callout and active_callout.bar or "MdQuoteBar" } },
              virt_text_pos = "inline",
              priority = 170,
            })
            decorate_inline_spans(buf, row0, line)
          end
        end
      else
        active_callout = nil
        if not raw then
          -- 6. Task Checkboxes & Bullet Lists
          local indent, marker, box = line:match("^(%s*)([%-%*%+])%s+%[([ xX%-])%]%s")
          if indent and marker and box then
            local pre_len = #indent + #marker + 5
            local icon, hl_g = "☐ ", "MdCheckTodo"
            if box == "x" or box == "X" then
              icon, hl_g = "☑ ", "MdCheckDone"
            elseif box == "-" then
              icon, hl_g = "⊟ ", "MdCheckProg"
            end
            api.nvim_buf_set_extmark(buf, ns, row0, #indent, {
              end_col = math.min(#line, pre_len),
              conceal = "",
              virt_text = { { icon, hl_g } },
              virt_text_pos = "inline",
              priority = 170,
            })
            if box == "x" or box == "X" then
              api.nvim_buf_set_extmark(buf, ns, row0, math.min(#line, pre_len), {
                end_col = #line,
                hl_group = "MdDoneText",
                priority = 140,
              })
            end
          else
            local b_indent, b_mark = line:match("^(%s*)([%-%*%+])%s+")
            if b_indent and b_mark then
              local lvl = math.floor(#b_indent / 2)
              local bul = (lvl == 0 and "▪ ") or (lvl == 1 and "▫ ") or "• "
              api.nvim_buf_set_extmark(buf, ns, row0, #b_indent, {
                end_col = #b_indent + 2,
                conceal = "",
                virt_text = { { bul, "MdBullet" } },
                virt_text_pos = "inline",
                priority = 165,
              })
            end
          end

          decorate_inline_spans(buf, row0, line)
        end
      end
    end
  end
end

function M.toggle(buf)
  buf = (buf and buf ~= 0) and buf or api.nvim_get_current_buf()
  local next_val = not M.is_enabled(buf)
  vim.b[buf].markdown_preview = next_val
  M.render(buf)
  M.render_images(buf)
  vim.cmd("redrawstatus")
  vim.notify("Markdown Preview: " .. (next_val and "ON (M1 Live)" or "OFF (Raw Text)"))
end

function M.toggle_images(buf)
  if not require("core.image").supported then
    vim.notify("Inline image preview is only enabled on macOS", vim.log.levels.INFO)
    return
  end
  buf = (buf and buf ~= 0) and buf or api.nvim_get_current_buf()
  state.inline_images = not state.inline_images
  M.render_images(buf)
  vim.notify("Markdown Inline Images: " .. (state.inline_images and "ON" or "OFF"))
end

function M.toggle_checkbox()
  local buf = api.nvim_get_current_buf()
  local row = api.nvim_win_get_cursor(0)[1]
  local line = api.nvim_buf_get_lines(buf, row - 1, row, false)[1] or ""
  local updated
  if line:match("^%s*[%-%*%+]%s+%[ %]") then
    updated = line:gsub("(%[) (%])", "%1x%2", 1)
  elseif line:match("^%s*[%-%*%+]%s+%[[xX%-]%]") then
    updated = line:gsub("(%[)[xX%-](%])", "%1 %2", 1)
  end
  if updated then
    api.nvim_buf_set_lines(buf, row - 1, row, false, { updated })
    M.render(buf)
  end
end

local function attach_buffer(buf)
  if vim.b[buf].core_md_attached then
    M.render(buf)
    M.render_images(buf)
    return
  end
  vim.b[buf].core_md_attached = true

  local aug = api.nvim_create_augroup("core_md_buf_" .. buf, { clear = true })
  api.nvim_create_autocmd({ "BufEnter", "CursorMoved", "CursorMovedI", "ModeChanged" }, {
    group = aug,
    buffer = buf,
    callback = function()
      M.render(buf)
    end,
  })
  api.nvim_create_autocmd({ "TextChanged", "TextChangedI" }, {
    group = aug,
    buffer = buf,
    callback = function()
      M.render(buf)
    end,
  })
  api.nvim_create_autocmd({ "BufEnter", "BufWritePost", "InsertLeave", "VimResized" }, {
    group = aug,
    buffer = buf,
    callback = function()
      M.render_images(buf)
    end,
  })

  local bopts = { buffer = buf, silent = true }
  vim.keymap.set("n", "<leader>mp", function() M.toggle(buf) end, vim.tbl_extend("force", bopts, { desc = "Toggle Markdown Live Preview" }))
  vim.keymap.set("n", "<leader>mi", function() M.toggle_images(buf) end, vim.tbl_extend("force", bopts, { desc = "Toggle Markdown Inline Images" }))
  vim.keymap.set("n", "<leader>mx", M.toggle_checkbox, vim.tbl_extend("force", bopts, { desc = "Toggle Markdown Checkbox" }))
  M.render(buf)
  M.render_images(buf)
end

function M.setup()
  M.apply_highlights()
  local aug = api.nvim_create_augroup("core_markdown_m1", { clear = true })

  api.nvim_create_autocmd("ColorScheme", {
    group = aug,
    callback = function()
      M.apply_highlights()
      for _, b in ipairs(api.nvim_list_bufs()) do
        if api.nvim_buf_is_loaded(b) and vim.bo[b].filetype == "markdown" then
          M.render(b)
        end
      end
    end,
  })

  api.nvim_create_autocmd("FileType", {
    group = aug,
    pattern = { "markdown" },
    callback = function(ev)
      attach_buffer(ev.buf)
    end,
  })

  api.nvim_create_user_command("MarkdownPreview", function()
    M.toggle(0)
  end, { desc = "Toggle M1 In-Place Markdown Live Preview" })
end

return M
