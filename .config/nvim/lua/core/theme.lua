-- =============================================================================
-- Unified Multi-Theme Engine (`graphite`, `noir`, `gruvbox`, `gruvbox-hard`)
-- =============================================================================
-- Reads `~/.config/themes/palettes.json` + `~/.config/themes/current`, watches
-- `current` via `vim.uv.new_fs_event()` for instant live reload across all open
-- Neovim instances, and provides `:Theme [name]` + `<Space>ut` live picker.

local M = {}

local is_rex = (vim.env.REX_BLOCK ~= nil and vim.env.REX_BLOCK ~= "")
  or (vim.env.REX_SERVER ~= nil and vim.env.REX_SERVER ~= "")
  or (vim.env.TERM_PROGRAM == "rex")
local target_name = is_rex and "rex" or "ghostty"

local themes_dir = vim.fn.expand("~/.config/themes")
local palettes_file = themes_dir .. "/palettes.json"
local current_file = themes_dir .. (is_rex and "/rex-current" or "/current")
local fallback_current_file = themes_dir .. "/current"
local opacity_file = themes_dir .. (is_rex and "/rex-opacity" or "/opacity")
local apply_script = themes_dir .. "/apply-theme"

local fs_watcher = nil
local catalog_cache = nil

local opacity_presets = {
  { val = 1.00, pct = "100%", label = "Solid Opaque" },
  { val = 0.94, pct = "94%",  label = "Subtle Matte" },
  { val = 0.88, pct = "88%",  label = "Soft Frost" },
  { val = 0.85, pct = "85%",  label = "macOS Frosted Glass" },
  { val = 0.78, pct = "78%",  label = "Clear Glass" },
  { val = 0.70, pct = "70%",  label = "Deep Crystal" },
}

-- Default fallback palette (`graphite`) mutated in-place on theme load
M.current = "graphite"
M.mode = "dark"
M.opacity = 0.85
M.palette = {
  primary = "#8c8c8c",
  badge_fg = "#141413",
  graphite = "#8c8c8c",
  silver = "#d4d4d2",
  rosewater = "#dcd3cd",
  flamingo = "#cfa5a5",
  pink = "#cca3be",
  mauve = "#c497b8",
  red = "#d07c7c",
  maroon = "#c48d8d",
  peach = "#d4a67a",
  yellow = "#ccb382",
  green = "#98be8c",
  teal = "#88b3a8",
  sky = "#8fb4c9",
  sapphire = "#82a4c2",
  blue = "#88adc9",
  lavender = "#b8c0cc",
  text = "#e5e5e3",
  subtext1 = "#c4c3bf",
  subtext0 = "#a3a29e",
  overlay2 = "#8c8c8c",
  overlay1 = "#7d7c78",
  overlay0 = "#6e6d6a",
  surface2 = "#4d4c49",
  surface1 = "#3a3937",
  surface0 = "#2b2a29",
  cursorline = "#282726",
  base = "#242322",
  mantle = "#1d1c1b",
  deep = "#181817",
  crust = "#141413",
  diff_add = "#252e24",
  diff_change = "#24292e",
  diff_delete = "#312323",
  diff_text = "#333d47",
  diag_err_bg = "#2c2222",
  diag_warn_bg = "#2c2922",
  diag_info_bg = "#22282c",
  diag_hint_bg = "#222a28",
}

local function read_file_str(path)
  local fd = vim.uv.fs_open(path, "r", 292)
  if not fd then
    return nil
  end
  local st = vim.uv.fs_fstat(fd)
  local data = st and vim.uv.fs_read(fd, st.size, 0) or nil
  vim.uv.fs_close(fd)
  return data
end

function M.load_catalog()
  local raw = read_file_str(palettes_file)
  if not raw then
    return nil
  end
  local ok, decoded = pcall(vim.json.decode, raw)
  if ok and type(decoded) == "table" and type(decoded.themes) == "table" then
    catalog_cache = decoded
    return decoded
  end
  return catalog_cache
end

local function resolve_theme_id(explicit_name)
  local cat = M.load_catalog()
  if not cat then
    return "graphite", nil
  end
  if explicit_name and cat.themes[explicit_name] then
    return explicit_name, cat.themes[explicit_name]
  end
  local cur_raw = read_file_str(current_file) or read_file_str(fallback_current_file)
  local cur = cur_raw and vim.trim(cur_raw) or nil
  if cur and cat.themes[cur] then
    return cur, cat.themes[cur]
  end
  local def = cat.default or "graphite"
  return def, cat.themes[def]
end

local function resolve_opacity()
  local raw = read_file_str(opacity_file)
  if raw then
    local n = tonumber(vim.trim(raw))
    if n then
      return math.max(0.40, math.min(1.00, n))
    end
  end
  return is_rex and 0.70 or 0.85
end

local function push_ghostty_osc(c, spec)
  if is_rex or type(vim.api.nvim_ui_send) ~= "function" or #vim.api.nvim_list_uis() == 0 then
    return
  end
  local cur_bg = (spec and spec.cursor) or c.rosewater
  local ansi = {
    c.surface1, c.red, c.green, c.yellow, c.sapphire, c.mauve, c.teal, c.subtext1,
    c.surface2, c.red, c.green, c.yellow, c.blue, c.pink, c.teal, c.text,
  }
  local seqs = {
    "\27]10;" .. c.text .. "\7",
    "\27]11;" .. c.base .. "\7",
    "\27]12;" .. cur_bg .. "\7",
  }
  for idx, col in ipairs(ansi) do
    seqs[#seqs + 1] = string.format("\27]4;%d;%s\7", idx - 1, col)
  end
  local payload = table.concat(seqs)
  if vim.env.TMUX ~= nil and vim.env.TMUX ~= "" then
    payload = "\27Ptmux;" .. payload:gsub("\27", "\27\27") .. "\27\\"
  end
  pcall(vim.api.nvim_ui_send, payload)
end

function M.apply(explicit_name, explicit_opacity)
  local tid, spec = resolve_theme_id(explicit_name)
  local op = explicit_opacity or resolve_opacity()
  local mode = "dark"
  if spec then
    mode = spec.mode == "light" and "light" or "dark"
    for k, v in pairs(spec) do
      if type(v) == "string" and v:sub(1, 1) == "#" then
        M.palette[k] = v
      end
    end
    M.palette.badge_fg = spec.badge_fg or M.palette.crust
    M.palette.graphite = spec.primary or M.palette.overlay2
  end
  M.current = tid
  M.mode = mode
  M.opacity = op

  local c = M.palette
  push_ghostty_osc(c, spec)
  local bfg = c.badge_fg or c.crust
  local canvas_bg = (op < 0.995) and "NONE" or c.base
  vim.cmd("highlight clear")
  if vim.fn.exists("syntax_on") == 1 then
    vim.cmd("syntax reset")
  end
  vim.o.background = mode
  vim.g.colors_name = tid

  local groups = {
    -- Core Editor Chrome (Synchronized with Ghostty Opacity)
    Normal = { fg = c.text, bg = canvas_bg },
    NormalNC = { fg = c.text, bg = canvas_bg },
    SignColumn = { fg = c.surface1, bg = canvas_bg },
    FoldColumn = { fg = c.overlay0, bg = canvas_bg },
    Folded = { fg = c.blue, bg = c.surface0 },
    CursorLine = { bg = c.cursorline },
    CursorColumn = { bg = c.cursorline },
    ColorColumn = { bg = c.surface0 },
    LineNr = { fg = c.surface2, bg = canvas_bg },
    CursorLineNr = { fg = c.text, bg = c.cursorline, bold = true },
    WinSeparator = { fg = c.surface2, bg = canvas_bg },
    VertSplit = { fg = c.surface2, bg = canvas_bg },
    EndOfBuffer = { fg = c.base, bg = canvas_bg },
    NonText = { fg = c.surface1 },
    Whitespace = { fg = c.surface1 },
    SpecialKey = { fg = c.surface2 },
    Conceal = { fg = c.overlay1 },
    Directory = { fg = c.blue, bold = true },
    Title = { fg = c.primary, bold = true },
    Visual = { bg = c.surface1, bold = true },
    VisualNOS = { bg = c.surface1 },
    Search = { fg = bfg, bg = c.sky },
    IncSearch = { fg = bfg, bg = c.peach, bold = true },
    CurSearch = { fg = bfg, bg = c.red, bold = true },
    Substitute = { fg = bfg, bg = c.pink },
    MatchParen = { fg = c.peach, bg = c.surface1, bold = true },
    ModeMsg = { fg = c.text, bold = true },
    MoreMsg = { fg = c.blue },
    WarningMsg = { fg = c.yellow },
    ErrorMsg = { fg = c.red, bold = true },
    Question = { fg = c.blue },
    QuickFixLine = { bg = c.surface0, bold = true },
    WinBar = { fg = c.subtext0, bg = canvas_bg },
    WinBarNC = { fg = c.overlay0, bg = canvas_bg },

    -- Floats & V3 Sharp Single-Border Completion Menu
    NormalFloat = { fg = c.text, bg = c.mantle },
    FloatBorder = { fg = c.surface1, bg = c.mantle },
    FloatTitle = { fg = bfg, bg = c.primary, bold = true },
    Pmenu = { fg = c.text, bg = c.mantle },
    PmenuBorder = { fg = c.surface1, bg = c.mantle },
    PmenuSel = { fg = c.text, bg = c.surface0, bold = true },
    PmenuKind = { fg = c.blue, bg = c.mantle },
    PmenuKindSel = { fg = c.blue, bg = c.surface0, bold = true },
    PmenuExtra = { fg = c.overlay0, bg = c.mantle },
    PmenuExtraSel = { fg = c.subtext0, bg = c.surface0 },
    PmenuSbar = { bg = c.mantle },
    PmenuThumb = { bg = c.surface1 },
    PmenuMatch = { fg = c.blue, bold = true },
    PmenuMatchSel = { fg = c.green, bold = true },

    -- Diff & Git
    DiffAdd = { bg = c.diff_add },
    DiffChange = { bg = c.diff_change },
    DiffDelete = { fg = c.red, bg = c.diff_delete },
    DiffText = { bg = c.diff_text, bold = true },
    Added = { fg = c.green },
    Changed = { fg = c.blue },
    Removed = { fg = c.red },

    -- Diagnostics
    DiagnosticError = { fg = c.red },
    DiagnosticWarn = { fg = c.yellow },
    DiagnosticInfo = { fg = c.sky },
    DiagnosticHint = { fg = c.teal },
    DiagnosticOk = { fg = c.green },
    DiagnosticVirtualTextError = { fg = c.red, bg = c.diag_err_bg },
    DiagnosticVirtualTextWarn = { fg = c.yellow, bg = c.diag_warn_bg },
    DiagnosticVirtualTextInfo = { fg = c.sky, bg = c.diag_info_bg },
    DiagnosticVirtualTextHint = { fg = c.teal, bg = c.diag_hint_bg },
    DiagnosticUnderlineError = { sp = c.red, undercurl = true },
    DiagnosticUnderlineWarn = { sp = c.yellow, undercurl = true },
    DiagnosticUnderlineInfo = { sp = c.sky, undercurl = true },
    DiagnosticUnderlineHint = { sp = c.teal, undercurl = true },
    LspInlayHint = { fg = c.overlay0, bg = "NONE", italic = true },
    LspReferenceText = { bg = c.surface0 },
    LspReferenceRead = { bg = c.surface0 },
    LspReferenceWrite = { bg = c.surface0, underline = true },

    -- Base Vim Syntax
    Comment = { fg = c.overlay1, italic = true },
    Constant = { fg = c.peach },
    String = { fg = c.green },
    Character = { fg = c.teal },
    Number = { fg = c.peach },
    Boolean = { fg = c.peach },
    Float = { fg = c.peach },
    Identifier = { fg = c.flamingo },
    Function = { fg = c.blue },
    Statement = { fg = c.mauve },
    Conditional = { fg = c.mauve },
    Repeat = { fg = c.mauve },
    Label = { fg = c.sapphire },
    Operator = { fg = c.sky },
    Keyword = { fg = c.mauve },
    Exception = { fg = c.mauve },
    PreProc = { fg = c.pink },
    Include = { fg = c.mauve },
    Define = { fg = c.pink },
    Macro = { fg = c.mauve },
    Type = { fg = c.yellow },
    StorageClass = { fg = c.yellow },
    Structure = { fg = c.yellow },
    Typedef = { fg = c.yellow },
    Special = { fg = c.pink },
    SpecialComment = { fg = c.flamingo },
    Delimiter = { fg = c.overlay2 },
    Todo = { fg = bfg, bg = c.flamingo, bold = true },
    Underlined = { underline = true },
    Error = { fg = c.red },

    -- Treesitter Highlights
    ["@variable"] = { fg = c.text },
    ["@variable.builtin"] = { fg = c.red },
    ["@variable.parameter"] = { fg = c.maroon },
    ["@variable.member"] = { fg = c.lavender },
    ["@constant"] = { fg = c.peach },
    ["@constant.builtin"] = { fg = c.peach },
    ["@constant.macro"] = { fg = c.mauve },
    ["@module"] = { fg = c.yellow, italic = true },
    ["@label"] = { fg = c.sapphire },
    ["@string"] = { fg = c.green },
    ["@string.documentation"] = { fg = c.teal },
    ["@string.regexp"] = { fg = c.peach },
    ["@string.escape"] = { fg = c.pink },
    ["@string.special"] = { fg = c.pink },
    ["@string.special.url"] = { fg = c.rosewater, italic = true, underline = true },
    ["@character"] = { fg = c.teal },
    ["@boolean"] = { fg = c.peach },
    ["@number"] = { fg = c.peach },
    ["@number.float"] = { fg = c.peach },
    ["@type"] = { fg = c.yellow },
    ["@type.builtin"] = { fg = c.yellow },
    ["@type.definition"] = { fg = c.yellow },
    ["@attribute"] = { fg = c.peach },
    ["@property"] = { fg = c.lavender },
    ["@function"] = { fg = c.blue },
    ["@function.builtin"] = { fg = c.peach },
    ["@function.call"] = { fg = c.blue },
    ["@function.macro"] = { fg = c.teal },
    ["@function.method"] = { fg = c.blue },
    ["@function.method.call"] = { fg = c.blue },
    ["@constructor"] = { fg = c.sapphire },
    ["@operator"] = { fg = c.sky },
    ["@keyword"] = { fg = c.mauve },
    ["@keyword.coroutine"] = { fg = c.mauve },
    ["@keyword.function"] = { fg = c.mauve },
    ["@keyword.operator"] = { fg = c.mauve },
    ["@keyword.import"] = { fg = c.mauve },
    ["@keyword.type"] = { fg = c.mauve },
    ["@keyword.modifier"] = { fg = c.mauve },
    ["@keyword.repeat"] = { fg = c.mauve },
    ["@keyword.return"] = { fg = c.mauve },
    ["@keyword.exception"] = { fg = c.mauve },
    ["@keyword.conditional"] = { fg = c.mauve },
    ["@punctuation.delimiter"] = { fg = c.overlay2 },
    ["@punctuation.bracket"] = { fg = c.overlay2 },
    ["@punctuation.special"] = { fg = c.pink },
    ["@comment"] = { fg = c.overlay1, italic = true },
    ["@comment.error"] = { fg = bfg, bg = c.red },
    ["@comment.warning"] = { fg = bfg, bg = c.yellow },
    ["@comment.todo"] = { fg = bfg, bg = c.flamingo },
    ["@comment.note"] = { fg = bfg, bg = c.blue },
    ["@markup.heading"] = { fg = c.blue, bold = true },
    ["@markup.strong"] = { fg = c.maroon, bold = true },
    ["@markup.italic"] = { fg = c.maroon, italic = true },
    ["@markup.strikethrough"] = { fg = c.text, strikethrough = true },
    ["@markup.link"] = { fg = c.lavender },
    ["@markup.link.url"] = { fg = c.rosewater, italic = true, underline = true },
    ["@markup.raw"] = { fg = c.teal },
    ["@markup.list"] = { fg = c.pink },
    ["@tag"] = { fg = c.mauve },
    ["@tag.builtin"] = { fg = c.mauve },
    ["@tag.attribute"] = { fg = c.teal, italic = true },
    ["@tag.delimiter"] = { fg = c.sky },
    ["@diff.plus"] = { fg = c.green },
    ["@diff.minus"] = { fg = c.red },
    ["@diff.delta"] = { fg = c.blue },

    -- LSP Semantic Tokens
    ["@lsp.type.class"] = { link = "@type" },
    ["@lsp.type.decorator"] = { link = "@attribute" },
    ["@lsp.type.enum"] = { link = "@type" },
    ["@lsp.type.enumMember"] = { link = "@constant" },
    ["@lsp.type.function"] = { link = "@function" },
    ["@lsp.type.interface"] = { fg = c.flamingo },
    ["@lsp.type.macro"] = { link = "@constant.macro" },
    ["@lsp.type.method"] = { link = "@function.method" },
    ["@lsp.type.namespace"] = { link = "@module" },
    ["@lsp.type.parameter"] = { link = "@variable.parameter" },
    ["@lsp.type.property"] = { link = "@property" },
    ["@lsp.type.struct"] = { link = "@type" },
    ["@lsp.type.type"] = { link = "@type" },
    ["@lsp.type.typeParameter"] = { link = "@type" },
    ["@lsp.type.variable"] = {},
    ["@lsp.typemod.function.defaultLibrary"] = { link = "@function.builtin" },
    ["@lsp.typemod.variable.defaultLibrary"] = { link = "@variable.builtin" },

    -- Custom Icon Palette Highlights
    IconBlue = { fg = c.blue },
    IconSapphire = { fg = c.sapphire },
    IconSky = { fg = c.sky },
    IconTeal = { fg = c.teal },
    IconGreen = { fg = c.green },
    IconYellow = { fg = c.yellow },
    IconPeach = { fg = c.peach },
    IconMaroon = { fg = c.maroon },
    IconRed = { fg = c.red },
    IconMauve = { fg = c.mauve },
    IconPink = { fg = c.pink },
    IconSub = { fg = c.overlay2 },
  }

  for name, hl_spec in pairs(groups) do
    vim.api.nvim_set_hl(0, name, hl_spec)
  end

  vim.api.nvim_exec_autocmds("ColorScheme", { pattern = tid, modeline = false })
end

function M.switch_global(theme_id)
  local cat = M.load_catalog()
  if not cat or not cat.themes[theme_id] then
    vim.notify("Unknown theme: " .. tostring(theme_id), vim.log.levels.ERROR)
    return
  end
  M.apply(theme_id)
  vim.system({ apply_script, "--target", target_name, theme_id }, { text = true }, function(res)
    vim.schedule(function()
      if res.code == 0 then
        vim.notify("Theme [" .. target_name .. "]: " .. cat.themes[theme_id].label .. " (" .. theme_id .. ")")
      end
    end)
  end)
end

local active_theme_picker = nil

local function close_theme_picker()
  local st = active_theme_picker
  if not st then
    return
  end
  active_theme_picker = nil
  vim.cmd("stopinsert")
  for _, w in ipairs(st.wins) do
    if w and vim.api.nvim_win_is_valid(w) then
      pcall(vim.api.nvim_win_close, w, true)
    end
  end
  for _, b in ipairs(st.bufs) do
    if b and vim.api.nvim_buf_is_valid(b) then
      pcall(vim.api.nvim_buf_delete, b, { force = true })
    end
  end
  if st.origin_win and vim.api.nvim_win_is_valid(st.origin_win) then
    pcall(vim.api.nvim_set_current_win, st.origin_win)
  end
end

function M.pick()
  local cat = M.load_catalog()
  if not cat then
    return
  end
  close_theme_picker()

  local initial_id = M.current
  local order = cat.order or vim.tbl_keys(cat.themes)
  local dark_all, light_all = {}, {}
  for _, tid in ipairs(order) do
    local t = cat.themes[tid]
    if t then
      local entry = {
        id = tid,
        label = t.label,
        family = t.family or "",
        mode = t.mode or "dark",
        desc = t.description or "",
        search_key = tid .. " " .. t.label .. " " .. (t.family or ""),
      }
      if t.mode == "light" then
        light_all[#light_all + 1] = entry
      else
        dark_all[#dark_all + 1] = entry
      end
    end
  end

  local col_idx = (cat.themes[initial_id] and cat.themes[initial_id].mode == "light") and 2 or 1
  local cols_filtered = { vim.deepcopy(dark_all), vim.deepcopy(light_all) }
  local sels = { 1, 1 }
  for i, e in ipairs(dark_all) do
    if e.id == initial_id then sels[1] = i; break end
  end
  for i, e in ipairs(light_all) do
    if e.id == initial_id then sels[2] = i; break end
  end
  local scrolls = { 1, 1 }

  local origin_win = vim.api.nvim_get_current_win()
  local W = math.min(92, math.max(66, math.floor(vim.o.columns * 0.68)))
  local LW = math.floor(W / 2)
  local RW = W - LW
  local list_h = math.min(14, math.max(8, vim.o.lines - 10))
  local total_h = list_h + 3
  local row = math.max(2, math.floor((vim.o.lines - total_h) * 0.42))
  local col = math.max(0, math.floor((vim.o.columns - W) / 2))

  local function mk_buf()
    local b = vim.api.nvim_create_buf(false, true)
    vim.bo[b].buftype = "nofile"
    vim.bo[b].bufhidden = "wipe"
    vim.bo[b].swapfile = false
    vim.bo[b].undolevels = -1
    return b
  end

  local inp_buf, hdr_buf, dark_buf, light_buf, ftr_buf = mk_buf(), mk_buf(), mk_buf(), mk_buf(), mk_buf()
  local base_cfg = { style = "minimal", relative = "editor", border = "none", zindex = 175 }

  local inp_win = vim.api.nvim_open_win(inp_buf, true, vim.tbl_extend("force", base_cfg, {
    row = row, col = col, width = W, height = 1, focusable = true,
  }))
  local hdr_win = vim.api.nvim_open_win(hdr_buf, false, vim.tbl_extend("force", base_cfg, {
    row = row + 1, col = col, width = W, height = 1, focusable = false, mouse = false,
  }))
  local dark_win = vim.api.nvim_open_win(dark_buf, false, vim.tbl_extend("force", base_cfg, {
    row = row + 2, col = col, width = LW, height = list_h, focusable = false, mouse = false,
  }))
  local light_win = vim.api.nvim_open_win(light_buf, false, vim.tbl_extend("force", base_cfg, {
    row = row + 2, col = col + LW, width = RW, height = list_h, focusable = false, mouse = false,
  }))
  local ftr_win = vim.api.nvim_open_win(ftr_buf, false, vim.tbl_extend("force", base_cfg, {
    row = row + 2 + list_h, col = col, width = W, height = 1, focusable = false, mouse = false,
  }))

  local p_ns = vim.api.nvim_create_namespace("core_theme_picker")
  local st = {
    origin_win = origin_win,
    wins = { inp_win, hdr_win, dark_win, light_win, ftr_win },
    bufs = { inp_buf, hdr_buf, dark_buf, light_buf, ftr_buf },
  }
  active_theme_picker = st

  local function sync_picker_hls()
    local c = M.palette
    local bfg = c.badge_fg or c.crust
    vim.api.nvim_set_hl(0, "ThmPickInput",     { fg = c.text, bg = c.crust, bold = true })
    vim.api.nvim_set_hl(0, "ThmPickBadge",     { fg = bfg, bg = c.primary, bold = true })
    vim.api.nvim_set_hl(0, "ThmPickColOn",     { fg = c.text, bg = c.surface1, bold = true })
    vim.api.nvim_set_hl(0, "ThmPickColOff",    { fg = c.overlay1, bg = c.surface0 })
    vim.api.nvim_set_hl(0, "ThmPickActiveBg",  { fg = c.text, bg = c.mantle })
    vim.api.nvim_set_hl(0, "ThmPickPassiveBg", { fg = c.subtext0, bg = c.deep })
    vim.api.nvim_set_hl(0, "ThmPickSel",       { fg = c.text, bg = c.surface0, bold = true })
    vim.api.nvim_set_hl(0, "ThmPickBar",       { fg = c.green, bg = c.surface0, bold = true })
    vim.api.nvim_set_hl(0, "ThmPickMeta",      { fg = c.overlay1 })
    vim.api.nvim_set_hl(0, "ThmPickGhost",     { fg = c.overlay0 })
    vim.api.nvim_set_hl(0, "ThmPickFooter",    { fg = c.subtext0, bg = c.crust })

    if vim.api.nvim_win_is_valid(inp_win) then
      vim.wo[inp_win].winhl = "Normal:ThmPickInput"
      vim.wo[hdr_win].winhl = "Normal:ThmPickColOff"
      vim.wo[dark_win].winhl = col_idx == 1 and "Normal:ThmPickActiveBg" or "Normal:ThmPickPassiveBg"
      vim.wo[light_win].winhl = col_idx == 2 and "Normal:ThmPickActiveBg" or "Normal:ThmPickPassiveBg"
      vim.wo[ftr_win].winhl = "Normal:ThmPickFooter"
    end
  end

  local function current_entry()
    local lst = cols_filtered[col_idx]
    if #lst > 0 and sels[col_idx] >= 1 and sels[col_idx] <= #lst then
      return lst[sels[col_idx]]
    end
    return nil
  end

  local function render_picker()
    if active_theme_picker ~= st or not vim.api.nvim_buf_is_valid(inp_buf) then
      return
    end
    sync_picker_hls()

    -- 1. Input bar decorations
    vim.api.nvim_buf_clear_namespace(inp_buf, p_ns, 0, -1)
    vim.api.nvim_buf_set_extmark(inp_buf, p_ns, 0, 0, {
      virt_text = { { " THEME ", "ThmPickBadge" }, { " ❯ ", "Title" } },
      virt_text_pos = "inline",
      right_gravity = false,
    })
    local q = vim.api.nvim_buf_get_lines(inp_buf, 0, 1, false)[1] or ""
    if q == "" then
      vim.api.nvim_buf_set_extmark(inp_buf, p_ns, 0, 0, {
        virt_text = { { "Search theme or family…", "ThmPickGhost" } },
        virt_text_pos = "inline",
        right_gravity = true,
      })
    end
    local op_pct = math.floor(M.opacity * 100 + 0.5)
    vim.api.nvim_buf_set_extmark(inp_buf, p_ns, 0, 0, {
      virt_text = { { string.format("^O:%d%%  Tab:Dark/Light  ^J/^K:Move  ", op_pct), "ThmPickMeta" } },
      virt_text_pos = "right_align",
    })

    -- 2. Column Headers (DARK | LIGHT)
    local d_txt = string.format(" %s DARK (%d)", col_idx == 1 and "●" or "○", #cols_filtered[1])
    local l_txt = string.format(" %s LIGHT (%d)", col_idx == 2 and "●" or "○", #cols_filtered[2])
    local d_pad = d_txt .. string.rep(" ", math.max(0, LW - vim.fn.strdisplaywidth(d_txt)))
    local l_pad = l_txt .. string.rep(" ", math.max(0, RW - vim.fn.strdisplaywidth(l_txt)))
    vim.bo[hdr_buf].modifiable = true
    vim.api.nvim_buf_set_lines(hdr_buf, 0, -1, false, { d_pad .. l_pad })
    vim.bo[hdr_buf].modifiable = false
    vim.api.nvim_buf_clear_namespace(hdr_buf, p_ns, 0, -1)
    vim.api.nvim_buf_set_extmark(hdr_buf, p_ns, 0, 0, {
      end_col = #d_pad,
      hl_group = col_idx == 1 and "ThmPickColOn" or "ThmPickColOff",
    })
    vim.api.nvim_buf_set_extmark(hdr_buf, p_ns, 0, #d_pad, {
      end_col = #d_pad + #l_pad,
      hl_group = col_idx == 2 and "ThmPickColOn" or "ThmPickColOff",
    })

    -- 3. Left (DARK) & Right (LIGHT) Columns
    local function render_col(side, buf_id, pane_w)
      local lst = cols_filtered[side]
      local is_focus = (col_idx == side)
      if #lst == 0 then
        sels[side] = 0
        scrolls[side] = 1
      else
        sels[side] = math.max(1, math.min(sels[side], #lst))
        if sels[side] < scrolls[side] then
          scrolls[side] = sels[side]
        elseif sels[side] >= scrolls[side] + list_h then
          scrolls[side] = sels[side] - list_h + 1
        end
      end

      local lines, marks = {}, {}
      if #lst == 0 then
        lines[1] = "   (no matches)"
        marks[1] = { empty = true }
      else
        local last = math.min(#lst, scrolls[side] + list_h - 1)
        for idx = scrolls[side], last do
          local e = lst[idx]
          local is_sel = is_focus and (idx == sels[side])
          local bar = is_sel and "▌ " or ((not is_focus and idx == sels[side]) and "▎ " or "  ")
          local mark = (e.id == initial_id) and " *" or ""
          local label = e.label .. mark
          local max_lbl = math.max(10, pane_w - #e.family - 7)
          if vim.fn.strdisplaywidth(label) > max_lbl then
            label = label:sub(1, max_lbl - 1) .. "…"
          end
          lines[#lines + 1] = bar .. " " .. label
          marks[#marks + 1] = { is_sel = is_sel, bar_end = #bar, family = e.family }
        end
      end

      vim.bo[buf_id].modifiable = true
      vim.api.nvim_buf_set_lines(buf_id, 0, -1, false, lines)
      vim.bo[buf_id].modifiable = false
      vim.api.nvim_buf_clear_namespace(buf_id, p_ns, 0, -1)

      for r_i, m in ipairs(marks) do
        local l0 = r_i - 1
        if m.empty then
          vim.api.nvim_buf_set_extmark(buf_id, p_ns, l0, 0, {
            end_col = #lines[r_i],
            hl_group = "ThmPickGhost",
          })
        else
          if m.is_sel then
            vim.api.nvim_buf_set_extmark(buf_id, p_ns, l0, 0, { line_hl_group = "ThmPickSel", priority = 90 })
            vim.api.nvim_buf_set_extmark(buf_id, p_ns, l0, 0, { end_col = m.bar_end, hl_group = "ThmPickBar", priority = 120 })
          end
          if m.family ~= "" then
            vim.api.nvim_buf_set_extmark(buf_id, p_ns, l0, 0, {
              virt_text = { { m.family .. "  ", "ThmPickMeta" } },
              virt_text_pos = "right_align",
            })
          end
        end
      end
    end

    render_col(1, dark_buf, LW)
    render_col(2, light_buf, RW)

    -- 4. Footer Description
    local cur_e = current_entry()
    local ftr_txt = cur_e and ("  [" .. cur_e.id .. "]  " .. cur_e.desc) or "  No matching theme in current column"
    vim.bo[ftr_buf].modifiable = true
    vim.api.nvim_buf_set_lines(ftr_buf, 0, -1, false, { ftr_txt })
    vim.bo[ftr_buf].modifiable = false
  end

  local function preview_current()
    local e = current_entry()
    if e and e.id ~= M.current then
      M.apply(e.id)
    end
    render_picker()
  end

  local function move_row(delta)
    local lst = cols_filtered[col_idx]
    if #lst == 0 then
      return
    end
    sels[col_idx] = ((sels[col_idx] - 1 + delta) % #lst) + 1
    preview_current()
  end

  local function switch_col()
    col_idx = (col_idx == 1) and 2 or 1
    preview_current()
  end

  local function cancel()
    close_theme_picker()
    if M.current ~= initial_id then
      M.apply(initial_id)
    end
  end

  local function confirm()
    local e = current_entry()
    close_theme_picker()
    if e then
      M.switch_global(e.id)
    elseif M.current ~= initial_id then
      M.apply(initial_id)
    end
  end

  local kopts = { buffer = inp_buf, silent = true, nowait = true }
  vim.keymap.set({ "i", "n" }, "<Down>", function() move_row(1) end, kopts)
  vim.keymap.set({ "i", "n" }, "<Up>", function() move_row(-1) end, kopts)
  vim.keymap.set({ "i", "n" }, "<C-j>", function() move_row(1) end, kopts)
  vim.keymap.set({ "i", "n" }, "<C-k>", function() move_row(-1) end, kopts)
  vim.keymap.set({ "i", "n" }, "<C-n>", function() move_row(1) end, kopts)
  vim.keymap.set({ "i", "n" }, "<C-p>", function() move_row(-1) end, kopts)
  vim.keymap.set("n", "j", function() move_row(1) end, kopts)
  vim.keymap.set("n", "k", function() move_row(-1) end, kopts)

  vim.keymap.set({ "i", "n" }, "<Tab>", switch_col, kopts)
  vim.keymap.set({ "i", "n" }, "<S-Tab>", switch_col, kopts)
  vim.keymap.set({ "i", "n" }, "<C-l>", switch_col, kopts)
  vim.keymap.set("n", "h", switch_col, kopts)
  vim.keymap.set("n", "l", switch_col, kopts)
  vim.keymap.set("n", "<Left>", switch_col, kopts)
  vim.keymap.set("n", "<Right>", switch_col, kopts)
  vim.keymap.set("n", "<C-h>", switch_col, kopts)
  vim.keymap.set("n", "<C-w>", "<Nop>", kopts)

  vim.keymap.set({ "i", "n" }, "<C-u>", function()
    vim.api.nvim_buf_set_lines(inp_buf, 0, -1, false, { "" })
  end, kopts)
  vim.keymap.set({ "i", "n" }, "<C-o>", function()
    local nxt = opacity_presets[1].val
    for idx, pr in ipairs(opacity_presets) do
      if math.abs(pr.val - M.opacity) < 0.015 then
        nxt = opacity_presets[(idx % #opacity_presets) + 1].val
        break
      end
    end
    M.set_opacity(nxt)
    render_picker()
  end, kopts)
  vim.keymap.set({ "i", "n" }, "<CR>", confirm, kopts)
  vim.keymap.set({ "i", "n" }, "<Esc>", cancel, kopts)
  vim.keymap.set({ "i", "n" }, "<C-c>", cancel, kopts)
  vim.keymap.set("n", "q", cancel, kopts)

  vim.api.nvim_create_autocmd({ "TextChangedI", "TextChanged" }, {
    buffer = inp_buf,
    callback = function()
      if active_theme_picker ~= st then
        return
      end
      local q = vim.trim(vim.api.nvim_buf_get_lines(inp_buf, 0, 1, false)[1] or "")
      if q == "" then
        cols_filtered[1] = vim.deepcopy(dark_all)
        cols_filtered[2] = vim.deepcopy(light_all)
      else
        cols_filtered[1] = vim.fn.matchfuzzy(dark_all, q, { key = "search_key" })
        cols_filtered[2] = vim.fn.matchfuzzy(light_all, q, { key = "search_key" })
      end
      sels[1], sels[2] = 1, 1
      scrolls[1], scrolls[2] = 1, 1
      preview_current()
    end,
  })

  vim.api.nvim_create_autocmd("WinLeave", {
    buffer = inp_buf,
    callback = function()
      vim.schedule(function()
        if active_theme_picker == st and vim.api.nvim_win_is_valid(inp_win) then
          pcall(vim.api.nvim_set_current_win, inp_win)
        end
      end)
    end,
  })

  render_picker()
  vim.cmd("startinsert!")
end

function M.set_opacity(val_or_str)
  local target = M.opacity
  if type(val_or_str) == "string" then
    local s = vim.trim(val_or_str):lower():gsub("%%$", "")
    if s == "toggle" then
      target = (M.opacity < 0.995) and 1.00 or 0.85
    elseif s == "opaque" or s == "solid" then
      target = 1.00
    else
      local num = tonumber(s)
      if not num then
        vim.notify("Invalid opacity: " .. tostring(val_or_str), vim.log.levels.ERROR)
        return
      end
      if num > 1.0 then
        num = num / 100.0
      end
      target = math.max(0.40, math.min(1.00, num))
    end
  elseif type(val_or_str) == "number" then
    target = val_or_str > 1.0 and (val_or_str / 100.0) or val_or_str
    target = math.max(0.40, math.min(1.00, target))
  end

  M.apply(M.current, target)
  local arg_str = string.format("%.2f", target)
  vim.system({ apply_script, "--target", target_name, "--opacity", arg_str }, { text = true }, function(res)
    vim.schedule(function()
      if res.code == 0 then
        vim.notify(string.format("Synchronized opacity [%s]: %d%%", target_name, math.floor(target * 100 + 0.5)))
      end
    end)
  end)
end

function M.pick_opacity()
  local initial_op = M.opacity
  local items = {}
  for _, pr in ipairs(opacity_presets) do
    local is_cur = math.abs(pr.val - initial_op) < 0.015
    items[#items + 1] = {
      icon = is_cur and "● " or "○ ",
      icon_hl = is_cur and "IconGreen" or "PickerSub",
      display = string.format("%-5s %s%s", pr.pct, pr.label, is_cur and "  *" or ""),
      meta = string.format("%.2f", pr.val),
      search_key = pr.pct .. " " .. pr.label,
      _direct_pos = true,
      op_val = pr.val,
      on_choice = function()
        M.set_opacity(pr.val)
      end,
    }
  end
  require("core.picker").open({
    origin_win = vim.api.nvim_get_current_win(),
    title = "OPACITY",
    badge_hl = "PickerBadgeTeal",
    preview = false,
    placeholder = "Select synchronized glass opacity…",
    items = items,
    on_select = function(item)
      if item and item.op_val and math.abs(item.op_val - M.opacity) >= 0.01 then
        M.apply(M.current, item.op_val)
      end
    end,
    on_cancel = function()
      if math.abs(M.opacity - initial_op) >= 0.01 then
        M.apply(M.current, initial_op)
      end
    end,
  })
end

local function start_watcher()
  if fs_watcher or not vim.uv.fs_stat(themes_dir) then
    return
  end
  fs_watcher = vim.uv.new_fs_event()
  if not fs_watcher then
    return
  end
  fs_watcher:start(themes_dir, {}, function(err, _filename)
    if err then
      return
    end
    vim.schedule(function()
      local new_id = resolve_theme_id(nil)
      local new_op = resolve_opacity()
      if new_id ~= M.current or math.abs(new_op - M.opacity) >= 0.005 then
        M.apply(new_id, new_op)
        vim.cmd.redrawstatus()
      end
    end)
  end)
end

function M.setup()
  M.apply(nil)
  start_watcher()

  vim.api.nvim_create_user_command("Theme", function(ctx)
    local arg = vim.trim(ctx.args or "")
    if arg == "" then
      M.pick()
    else
      M.switch_global(arg)
    end
  end, {
    nargs = "?",
    desc = "Switch global theme across Ghostty, Tmux & Neovim",
    complete = function()
      local cat = M.load_catalog()
      return cat and (cat.order or vim.tbl_keys(cat.themes)) or {}
    end,
  })

  vim.api.nvim_create_user_command("Opacity", function(ctx)
    local arg = vim.trim(ctx.args or "")
    if arg == "" then
      M.pick_opacity()
    else
      M.set_opacity(arg)
    end
  end, {
    nargs = "?",
    desc = "Set synchronized opacity (e.g. 85, 100, toggle)",
    complete = function()
      return { "100", "94", "88", "85", "78", "70", "toggle" }
    end,
  })

  vim.keymap.set("n", "<leader>ut", M.pick, { desc = "Switch UI Theme" })
  vim.keymap.set("n", "<leader>uo", M.pick_opacity, { desc = "Switch Background Opacity" })
end

return M
