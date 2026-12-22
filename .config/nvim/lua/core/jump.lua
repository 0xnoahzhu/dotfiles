-- =============================================================================
-- Native 2-Character Screen Jump (`s`) with Sharp Square Label Badges
-- =============================================================================
-- Replaces `flash.nvim` with ~100 lines of zero-plugin Lua + overlay extmarks.

local M = {}

local theme = require("core.theme")
local ns = vim.api.nvim_create_namespace("core_jump")
local labels = "asdfghjklqwertyuiopzxcvbnmASDFGHJKLQWERTYUIOPZXCVBNM"

function M.apply_highlights()
  local c = theme.palette
  local bfg = c.badge_fg or c.crust
  vim.api.nvim_set_hl(0, "JumpLabel", { fg = bfg, bg = c.green, bold = true })
  vim.api.nvim_set_hl(0, "JumpMatch", { fg = bfg, bg = c.blue, bold = true })
  vim.api.nvim_set_hl(0, "JumpBackdrop", { fg = c.overlay0 })
end

local function read_char()
  local ok, ch = pcall(vim.fn.getcharstr)
  if not ok or not ch or ch == "" or ch == "\27" then
    return nil
  end
  return ch
end

function M.jump()
  local c1 = read_char()
  if not c1 then
    return
  end
  local c2 = read_char()
  if not c2 then
    return
  end

  local needle = c1 .. c2
  local fold_case = vim.o.ignorecase and not (vim.o.smartcase and needle:find("%u"))
  if fold_case then
    needle = needle:lower()
  end

  local win = vim.api.nvim_get_current_win()
  local buf = vim.api.nvim_win_get_buf(win)
  local top = vim.fn.line("w0", win)
  local bot = vim.fn.line("w$", win)
  local cur_pos = vim.api.nvim_win_get_cursor(win)

  local lines = vim.api.nvim_buf_get_lines(buf, top - 1, bot, false)
  local targets = {}

  for idx, raw in ipairs(lines) do
    local lnum = top + idx - 1
    local hay = fold_case and raw:lower() or raw
    local start = 1
    while true do
      local s = hay:find(needle, start, true)
      if not s then
        break
      end
      if not (lnum == cur_pos[1] and (s - 1) == cur_pos[2]) then
        targets[#targets + 1] = { lnum = lnum, col = s - 1 }
      end
      start = s + 1
    end
  end

  if #targets == 0 then
    return
  end
  if #targets == 1 then
    vim.cmd("normal! m'")
    vim.api.nvim_win_set_cursor(win, { targets[1].lnum, targets[1].col })
    return
  end

  -- Sort targets by Manhattan distance to current cursor so home-row keys get closest hits
  table.sort(targets, function(a, b)
    local da = math.abs(a.lnum - cur_pos[1]) * 4 + math.abs(a.col - cur_pos[2])
    local db = math.abs(b.lnum - cur_pos[1]) * 4 + math.abs(b.col - cur_pos[2])
    return da < db
  end)

  local map_tbl = {}
  vim.api.nvim_buf_set_extmark(buf, ns, top - 1, 0, {
    end_row = bot,
    hl_group = "JumpBackdrop",
    priority = 500,
  })

  for i, t in ipairs(targets) do
    if i > #labels then
      break
    end
    local lbl = labels:sub(i, i)
    map_tbl[lbl] = t
    vim.api.nvim_buf_set_extmark(buf, ns, t.lnum - 1, t.col, {
      virt_text = { { lbl, "JumpLabel" } },
      virt_text_pos = "overlay",
      priority = 1000,
    })
  end

  vim.cmd.redraw()
  local pick = read_char()
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  vim.cmd.redraw()

  if pick and map_tbl[pick] then
    vim.cmd("normal! m'")
    vim.api.nvim_win_set_cursor(win, { map_tbl[pick].lnum, map_tbl[pick].col })
  end
end

function M.setup()
  M.apply_highlights()
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("core_jump_hl", { clear = true }),
    callback = M.apply_highlights,
  })
  vim.keymap.set({ "n", "x", "o" }, "s", M.jump, { desc = "Jump to 2-char target" })
end

return M
