-- =============================================================================
-- Native 6:V3 Zero-Popup Inline Statusline Notifier & LSP Progress Tracker
-- =============================================================================
-- Design 6:V3:
--   - Zero floating toast popups blocking code in the upper-right corner!
--   - `vim.notify` and `LspProgress` render quietly inline on the right side
--     of the statusline and auto-expire cleanly.
--   - Warnings & errors are also recorded into `:messages` history without
--     triggering blocking `Press ENTER` prompts.

local M = {}

local current_note = nil --- @type { text: string, hl: string }?
local note_timer = nil   --- @type uv.uv_timer_t?
local lsp_progress = {}  --- @type table<string, string>

local level_spec = {
  [vim.log.levels.ERROR] = { icon = " ", hl = "StlNoteErr" },
  [vim.log.levels.WARN]  = { icon = " ", hl = "StlNoteWarn" },
  [vim.log.levels.INFO]  = { icon = "✓ ", hl = "StlNoteOk" },
  [vim.log.levels.DEBUG] = { icon = "• ", hl = "StlMuted" },
  [vim.log.levels.TRACE] = { icon = "• ", hl = "StlMuted" },
}

local function sanitize(msg)
  local first = tostring(msg or ""):gsub("\r", ""):match("([^\n]+)") or ""
  first = vim.trim(first)
  if #first > 48 then
    first = first:sub(1, 47) .. "…"
  end
  return first:gsub("%%", "%%%%")
end

function M.send(msg, level, _opts)
  local lvl = level or vim.log.levels.INFO
  local text = sanitize(msg)
  if text == "" then
    return
  end

  local spec = level_spec[lvl] or level_spec[vim.log.levels.INFO]
  current_note = {
    text = spec.icon .. text,
    hl = spec.hl,
  }

  -- Record warnings/errors into :messages history silently (no UI echo spam)
  if lvl >= vim.log.levels.WARN and #vim.api.nvim_list_uis() > 0 then
    local echo_hl = lvl == vim.log.levels.ERROR and "ErrorMsg" or "WarningMsg"
    pcall(vim.api.nvim_echo, { { tostring(msg), echo_hl } }, true, {})
  end

  if not note_timer then
    note_timer = assert(vim.uv.new_timer())
  end
  note_timer:stop()
  local ttl = lvl >= vim.log.levels.WARN and 4500 or 2600
  note_timer:start(ttl, 0, vim.schedule_wrap(function()
    current_note = nil
    vim.cmd.redrawstatus()
  end))

  vim.schedule(function()
    vim.cmd.redrawstatus()
  end)
end

function M.status()
  if current_note then
    return "%#" .. current_note.hl .. "# " .. current_note.text .. "  "
  end
  local _, prog = next(lsp_progress)
  if prog then
    return "%#StlMuted# " .. prog .. "  "
  end
  return ""
end

function M.setup()
  vim.notify = M.send

  local aug = vim.api.nvim_create_augroup("core_notify_progress", { clear = true })
  vim.api.nvim_create_autocmd("LspProgress", {
    group = aug,
    callback = function(ev)
      local client = vim.lsp.get_client_by_id(ev.data.client_id)
      local cname = client and client.name or "lsp"
      local params = ev.data.params or {}
      local val = params.value or {}
      local key = tostring(ev.data.client_id) .. ":" .. tostring(params.token or "default")

      if val.kind == "end" then
        lsp_progress[key] = nil
      else
        local piece = val.title or val.message or "working"
        if val.percentage then
          piece = string.format("%s %d%%", piece, val.percentage)
        end
        lsp_progress[key] = "⟳ " .. sanitize(cname .. ": " .. piece)
      end
      vim.cmd.redrawstatus()
    end,
  })
end

return M
