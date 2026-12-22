-- =============================================================================
-- Native Zero-Plugin Git Gutter, Branch Tracker & 4:V2 Hunk/Blame Cards
-- =============================================================================
-- Replaces `gitsigns.nvim` using Neovim's built-in C `vim.diff` (xdiff) engine
-- and async `vim.system` git queries.

local M = {}

local theme = require("core.theme")
local ns = vim.api.nvim_create_namespace("core_git_signs")
local state = {} --- @type table<integer, { root: string, rel: string, head_lines: string[]?, hunks: table[], timer: uv.uv_timer_t? }>

function M.apply_highlights()
  local c = theme.palette
  local hl = function(name, val)
    vim.api.nvim_set_hl(0, name, val)
  end
  hl("GitSignAdd",    { fg = c.green, bg = "NONE" })
  hl("GitSignChange", { fg = c.blue, bg = "NONE" })
  hl("GitSignDelete", { fg = c.red, bg = "NONE" })
end

local function compute_hunks(buf)
  local st = state[buf]
  if not st or not vim.api.nvim_buf_is_valid(buf) then
    return
  end
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  st.hunks = {}

  local cur_lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  if not st.head_lines then
    -- Untracked or newly created file in repo: mark non-empty buffer as added
    if #cur_lines > 0 and not (#cur_lines == 1 and cur_lines[1] == "") then
      st.hunks[#st.hunks + 1] = {
        type = "add",
        head_start = 1,
        head_count = 0,
        buf_start = 1,
        buf_count = #cur_lines,
      }
      for l = 0, #cur_lines - 1 do
        vim.api.nvim_buf_set_extmark(buf, ns, l, 0, {
          sign_text = "▎",
          sign_hl_group = "GitSignAdd",
          priority = 10,
        })
      end
    end
    return
  end

  local a = table.concat(st.head_lines, "\n") .. "\n"
  local b = table.concat(cur_lines, "\n") .. "\n"
  if a == b then
    return
  end

  local indices = vim.text.diff(a, b, { result_type = "indices", algorithm = "histogram" })
  ---@cast indices integer[][]?
  local total = math.max(1, #cur_lines)

  for _, h in ipairs(indices or {}) do
    local hs, hc, bs, bc = h[1], h[2], h[3], h[4]
    local htype = (hc == 0 and "add") or (bc == 0 and "delete") or "change"
    st.hunks[#st.hunks + 1] = {
      type = htype,
      head_start = hs,
      head_count = hc,
      buf_start = math.max(1, bs),
      buf_count = bc,
    }

    if bc == 0 then
      local row = math.min(total - 1, math.max(0, bs - 1))
      vim.api.nvim_buf_set_extmark(buf, ns, row, 0, {
        sign_text = "",
        sign_hl_group = "GitSignDelete",
        priority = 12,
      })
    else
      local sign_hl = htype == "add" and "GitSignAdd" or "GitSignChange"
      for l = bs, bs + bc - 1 do
        if l >= 1 and l <= total then
          vim.api.nvim_buf_set_extmark(buf, ns, l - 1, 0, {
            sign_text = "▎",
            sign_hl_group = sign_hl,
            priority = 10,
          })
        end
      end
    end
  end
end

local function refresh_git_base(buf)
  if not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].buftype ~= "" or vim.b[buf].bigfile then
    return
  end
  local filepath = vim.api.nvim_buf_get_name(buf)
  if filepath == "" then
    return
  end
  local real = vim.uv.fs_realpath(filepath) or filepath
  local dir = vim.fn.fnamemodify(real, ":h")
  if vim.uv.fs_stat(dir) == nil then
    return
  end

  vim.system({ "git", "-C", dir, "rev-parse", "--show-toplevel", "--abbrev-ref", "HEAD" }, { text = true }, function(res)
    if res.code ~= 0 or not res.stdout then
      return
    end
    local lines = vim.split(vim.trim(res.stdout), "\n", { plain = true })
    local root = lines[1]
    local branch = lines[2] or ""
    if not root or root == "" then
      return
    end
    local rel = real:sub(1, #root + 1) == (root .. "/") and real:sub(#root + 2) or vim.fn.fnamemodify(real, ":t")

    vim.system({ "git", "-C", root, "show", "HEAD:" .. rel }, { text = true }, function(show_res)
      vim.schedule(function()
        if not vim.api.nvim_buf_is_valid(buf) then
          return
        end
        vim.b[buf].git_branch = branch
        state[buf] = state[buf] or {}
        state[buf].root = root
        state[buf].rel = rel
        if show_res.code == 0 and show_res.stdout then
          local raw = show_res.stdout:gsub("\r\n", "\n")
          if raw:sub(-1) == "\n" then
            raw = raw:sub(1, -2)
          end
          state[buf].head_lines = vim.split(raw, "\n", { plain = true })
        else
          state[buf].head_lines = nil
        end
        compute_hunks(buf)
        vim.cmd.redrawstatus()
      end)
    end)
  end)
end

local function current_hunk(buf)
  local st = state[buf]
  if not st or not st.hunks or #st.hunks == 0 then
    return nil
  end
  local lnum = vim.api.nvim_win_get_cursor(0)[1]
  for idx, h in ipairs(st.hunks) do
    local s = h.buf_start
    local e = math.max(s, s + h.buf_count - 1)
    if lnum >= s and lnum <= e then
      return h, idx
    end
  end
  return nil
end

function M.nav_hunk(dir)
  if vim.wo.diff then
    vim.cmd.normal({ dir > 0 and "]c" or "[c", bang = true })
    return
  end
  local buf = vim.api.nvim_get_current_buf()
  local st = state[buf]
  if not st or not st.hunks or #st.hunks == 0 then
    require("core.notify").send("No git hunks in buffer", vim.log.levels.INFO)
    return
  end
  local lnum = vim.api.nvim_win_get_cursor(0)[1]
  local target = nil
  if dir > 0 then
    for _, h in ipairs(st.hunks) do
      if h.buf_start > lnum then
        target = h
        break
      end
    end
    target = target or st.hunks[1]
  else
    for i = #st.hunks, 1, -1 do
      if st.hunks[i].buf_start < lnum then
        target = st.hunks[i]
        break
      end
    end
    target = target or st.hunks[#st.hunks]
  end
  if target then
    vim.api.nvim_win_set_cursor(0, { math.min(vim.api.nvim_buf_line_count(buf), target.buf_start), 0 })
  end
end

function M.preview_hunk()
  local buf = vim.api.nvim_get_current_buf()
  local st = state[buf]
  local h, idx = current_hunk(buf)
  if not st or not h then
    require("core.notify").send("No git hunk at cursor", vim.log.levels.INFO)
    return
  end
  local lines = {
    string.format("@@ -%d,%d +%d,%d @@  (hunk %d/%d)", h.head_start, h.head_count, h.buf_start, h.buf_count, idx, #st.hunks),
    "───",
  }
  local line_hls = { [1] = "CardDiffHunk" }

  if st.head_lines and h.head_count > 0 then
    for i = h.head_start, h.head_start + h.head_count - 1 do
      lines[#lines + 1] = "- " .. (st.head_lines[i] or "")
      line_hls[#lines] = "CardDiffDel"
    end
  end
  if h.buf_count > 0 then
    local cur = vim.api.nvim_buf_get_lines(buf, h.buf_start - 1, h.buf_start - 1 + h.buf_count, false)
    for _, l in ipairs(cur) do
      lines[#lines + 1] = "+ " .. l
      line_hls[#lines] = "CardDiffAdd"
    end
  end

  require("core.hover").open_card(lines, {
    bar_hl = "CardBarGreen",
    line_hls = line_hls,
    max_width = 84,
  })
end

function M.reset_hunk()
  local buf = vim.api.nvim_get_current_buf()
  local st = state[buf]
  local h = current_hunk(buf)
  if not st or not st.head_lines or not h then
    require("core.notify").send("No tracked git hunk at cursor", vim.log.levels.WARN)
    return
  end
  local repl = {}
  for i = h.head_start, h.head_start + h.head_count - 1 do
    repl[#repl + 1] = st.head_lines[i]
  end
  if h.buf_count == 0 then
    vim.api.nvim_buf_set_lines(buf, h.buf_start, h.buf_start, false, repl)
  else
    vim.api.nvim_buf_set_lines(buf, h.buf_start - 1, h.buf_start - 1 + h.buf_count, false, repl)
  end
  compute_hunks(buf)
  require("core.notify").send("Hunk reset to HEAD", vim.log.levels.INFO)
end

function M.blame_line()
  local buf = vim.api.nvim_get_current_buf()
  local st = state[buf]
  if not st or not st.root or not st.rel then
    require("core.notify").send("File is not inside a git repository", vim.log.levels.WARN)
    return
  end
  local lnum = vim.api.nvim_win_get_cursor(0)[1]
  vim.system({ "git", "-C", st.root, "blame", "--porcelain", "-L", lnum .. "," .. lnum, "--", st.rel }, { text = true }, function(res)
    vim.schedule(function()
      if res.code ~= 0 or not res.stdout then
        require("core.notify").send("No git blame info for line", vim.log.levels.INFO)
        return
      end
      local sha = res.stdout:match("^(%x+)") or ""
      local author = res.stdout:match("\nauthor ([^\n]+)") or "Unknown"
      local atime = tonumber(res.stdout:match("\nauthor%-time (%d+)") or "0") or 0
      local summary = res.stdout:match("\nsummary ([^\n]+)") or ""
      local date_str = atime > 0 and os.date("%Y-%m-%d %H:%M", atime) or ""
      local short_sha = sha:match("^0+$") and "uncommitted" or sha:sub(1, 8)
      local lines = {
        string.format("%s  %s  %s", short_sha, author, date_str),
        "───",
        summary ~= "" and summary or "(Working tree changes)",
      }
      require("core.hover").open_card(lines, {
        bar_hl = "CardBarGreen",
        line_hls = { [1] = "CardDiffHunk" },
      })
    end)
  end)
end

function M.refresh_all()
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) then
      refresh_git_base(buf)
    end
  end
end

function M.setup()
  M.apply_highlights()
  local aug = vim.api.nvim_create_augroup("core_git", { clear = true })

  vim.api.nvim_create_autocmd("ColorScheme", {
    group = aug,
    callback = M.apply_highlights,
  })

  vim.api.nvim_create_autocmd({ "BufEnter", "BufWritePost", "FocusGained" }, {
    group = aug,
    callback = function(ev)
      refresh_git_base(ev.buf)
    end,
  })

  vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI" }, {
    group = aug,
    callback = function(ev)
      local st = state[ev.buf]
      if not st then
        return
      end
      if not st.timer then
        st.timer = assert(vim.uv.new_timer())
      end
      st.timer:stop()
      st.timer:start(120, 0, vim.schedule_wrap(function()
        compute_hunks(ev.buf)
      end))
    end,
  })

  vim.api.nvim_create_autocmd("BufWipeout", {
    group = aug,
    callback = function(ev)
      local st = state[ev.buf]
      if st and st.timer then
        st.timer:stop()
        st.timer:close()
      end
      state[ev.buf] = nil
    end,
  })

  local map = vim.keymap.set
  map("n", "]h", function() M.nav_hunk(1) end, { desc = "Next Git hunk" })
  map("n", "[h", function() M.nav_hunk(-1) end, { desc = "Prev Git hunk" })
  map("n", "<leader>hp", M.preview_hunk, { desc = "Preview Git hunk" })
  map("n", "<leader>hr", M.reset_hunk, { desc = "Reset Git hunk" })
  map("n", "<leader>hb", M.blame_line, { desc = "Git blame line" })
  map("n", "<leader>ghp", M.preview_hunk, { desc = "Preview Git hunk" })
  map("n", "<leader>ghr", M.reset_hunk, { desc = "Reset Git hunk" })
  map("n", "<leader>ghb", M.blame_line, { desc = "Git blame line" })
end

return M
