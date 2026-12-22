-- =============================================================================
-- Native 5:V1 Dual-Edge Seamless Square Statusline + 6:V3 Inline Status
-- =============================================================================

local M = {}

local theme = require("core.theme")

local mode_map = {
  ["n"]   = { "NORMAL",   "StlModeNormal" },
  ["no"]  = { "O-PEND",   "StlModeNormal" },
  ["nov"] = { "O-PEND",   "StlModeNormal" },
  ["noV"] = { "O-PEND",   "StlModeNormal" },
  ["niI"] = { "NORMAL",   "StlModeNormal" },
  ["i"]   = { "INSERT",   "StlModeInsert" },
  ["ic"]  = { "INSERT",   "StlModeInsert" },
  ["ix"]  = { "INSERT",   "StlModeInsert" },
  ["v"]   = { "VISUAL",   "StlModeVisual" },
  ["vs"]  = { "VISUAL",   "StlModeVisual" },
  ["V"]   = { "V-LINE",   "StlModeVisual" },
  ["\22"] = { "V-BLOCK",  "StlModeVisual" },
  ["s"]   = { "SELECT",   "StlModeVisual" },
  ["S"]   = { "S-LINE",   "StlModeVisual" },
  ["R"]   = { "REPLACE",  "StlModeReplace" },
  ["Rc"]  = { "REPLACE",  "StlModeReplace" },
  ["c"]   = { "COMMAND",  "StlModeCommand" },
  ["cv"]  = { "COMMAND",  "StlModeCommand" },
  ["t"]   = { "TERMINAL", "StlModeInsert" },
}

function M.apply_highlights()
  local c = theme.palette
  local hl = function(name, val)
    vim.api.nvim_set_hl(0, name, val)
  end
  local bfg = c.badge_fg or c.crust
  local canvas_bg = ((theme.opacity or 1.0) < 0.995) and "NONE" or c.base
  hl("StatusLine",     { fg = c.text, bg = canvas_bg })
  hl("StatusLineNC",   { fg = c.overlay1, bg = canvas_bg })
  hl("StlModeNormal",  { fg = bfg, bg = c.primary, bold = true })
  hl("StlModeInsert",  { fg = bfg, bg = c.green, bold = true })
  hl("StlModeVisual",  { fg = bfg, bg = c.mauve, bold = true })
  hl("StlModeCommand", { fg = bfg, bg = c.peach, bold = true })
  hl("StlModeReplace", { fg = bfg, bg = c.red, bold = true })
  hl("StlModeImage",   { fg = bfg, bg = c.sky, bold = true })
  hl("StlMdPreview",   { fg = bfg, bg = c.green, bold = true })
  hl("StlMdRaw",       { fg = c.subtext0, bg = c.surface0, bold = true })
  hl("StlBlock",       { fg = c.text, bg = c.surface0 })
  hl("StlBlockAlt",    { fg = c.text, bg = c.surface1, bold = true })
  hl("StlMuted",       { fg = c.overlay1, bg = canvas_bg })
  hl("StlNoteOk",      { fg = c.green, bg = canvas_bg, bold = true })
  hl("StlNoteWarn",    { fg = c.yellow, bg = canvas_bg, bold = true })
  hl("StlNoteErr",     { fg = c.red, bg = canvas_bg, bold = true })
  hl("StlGit",         { fg = c.mauve, bg = c.surface0 })
  hl("StlErr",         { fg = c.red, bg = c.surface0, bold = true })
  hl("StlWarn",        { fg = c.yellow, bg = c.surface0, bold = true })
  hl("StlInfo",        { fg = c.teal, bg = c.surface0 })
  hl("StlPos",         { fg = bfg, bg = c.teal, bold = true })
end

function M.render()
  local is_img = (vim.bo.filetype == "image")
  local m = is_img and { "IMAGE", "StlModeImage" }
    or mode_map[vim.api.nvim_get_mode().mode]
    or { "NVIM", "StlModeNormal" }
  local parts = { "%#", m[2], "# ", m[1], " " }

  -- File block
  local fname = vim.fn.expand("%:~:.")
  if vim.bo.filetype == "dashboard" then
    fname = "[Dashboard]"
  elseif fname == "" then
    fname = "[No Name]"
  end
  local flags = ""
  if not is_img then
    if vim.bo.modified then
      flags = " ●"
    elseif vim.bo.buftype == "" and (not vim.bo.modifiable or vim.bo.readonly) then
      flags = " "
    end
  end
  parts[#parts + 1] = "%#StlBlockAlt# " .. fname:gsub("%%", "%%%%") .. flags .. " "

  if is_img and vim.b.image_summary then
    parts[#parts + 1] = "%#StlBlock# " .. tostring(vim.b.image_summary):gsub("%%", "%%%%") .. " "
  elseif vim.bo.filetype == "markdown" and package.loaded["core.markdown"] then
    local md_on = package.loaded["core.markdown"].is_enabled(0)
    parts[#parts + 1] = md_on and "%#StlMdPreview# MD:PREVIEW " or "%#StlMdRaw# MD:RAW "
  end

  -- Git branch block (from native core.git)
  local head = vim.b.git_branch
  if head and head ~= "" then
    parts[#parts + 1] = "%#StlGit#  " .. head .. " "
  end

  parts[#parts + 1] = "%#StatusLine#%="

  -- 6:V3 inline notification / LSP progress text
  local note = package.loaded["core.notify"]
  if note then
    local inline = note.status()
    if inline ~= "" then
      parts[#parts + 1] = inline
    end
  end

  -- Diagnostics block
  local counts = vim.diagnostic.count(0)
  local errs = counts[vim.diagnostic.severity.ERROR] or 0
  local warns = counts[vim.diagnostic.severity.WARN] or 0
  local infos = (counts[vim.diagnostic.severity.INFO] or 0) + (counts[vim.diagnostic.severity.HINT] or 0)
  if errs > 0 or warns > 0 or infos > 0 then
    if errs > 0 then
      parts[#parts + 1] = "%#StlErr#  " .. errs .. " "
    end
    if warns > 0 then
      parts[#parts + 1] = "%#StlWarn#  " .. warns .. " "
    end
    if infos > 0 then
      parts[#parts + 1] = "%#StlInfo#  " .. infos .. " "
    end
  end

  -- Active LSP clients block
  local clients = vim.lsp.get_clients({ bufnr = 0 })
  if #clients > 0 then
    local names = {}
    for _, c in ipairs(clients) do
      names[#names + 1] = c.name
    end
    parts[#parts + 1] = "%#StlBlock# " .. table.concat(names, ", ") .. " "
  end

  -- Line:Column or Image Scale square badge
  if vim.bo.filetype == "dashboard" then
    parts[#parts + 1] = "%#StlPos# 0.13 "
  elseif is_img then
    parts[#parts + 1] = "%#StlPos# " .. (vim.b.image_scale or "100%") .. " "
  else
    parts[#parts + 1] = "%#StlPos# %l:%c "
  end
  return table.concat(parts)
end

function M.setup()
  M.apply_highlights()
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("core_statusline_hl", { clear = true }),
    callback = M.apply_highlights,
  })
  _G.CoreStatusline = M.render
  vim.o.statusline = "%!v:lua.CoreStatusline()"
end

return M
