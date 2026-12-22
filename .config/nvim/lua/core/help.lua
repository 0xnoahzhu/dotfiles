-- =============================================================================
-- Native H4 Dual-Column Full-Stack Workspace Manual (`<Space>?` / `:Manual`)
-- =============================================================================
-- Complete keybinding & command reference across Neovim 0.13, Tmux, Ghostty & Zsh.
--   - Top Band   (Surface0): `[ MANUAL ]  <Active Chapter>   /:Search · 1-9 · q`
--   - Left Pane  (Deep)    : 9 Chapters (`j/k`, `Ctrl-j/k`, `Tab`, `1..9`)
--   - Right Pane (Mantle)  : Complete keybindings (`J/K` or `Ctrl-d/u` scrolls)
--   - Press `/` anytime to search across every shortcut in all 9 chapters.

local M = {}

local api, fn = vim.api, vim.fn
local theme = require("core.theme")
local ns = api.nvim_create_namespace("core_help_h4")

local chapters = {
  {
    title = "Themes & Opacity",
    sections = {
      {
        heading = "NEOVIM THEME & OPACITY",
        color = "HelpSecGreen",
        items = {
          { "<Space>ut / <Space>fc",  "Open dual-column (Dark | Light) live theme switcher (22 themes)" },
          { ":Theme [name]",          "Open Theme Switcher UI or apply a palette directly by name" },
          { "<Space>uo / :Opacity",   "Open synchronized frosted-glass opacity picker (100%..70%)" },
          { "u  (on Dashboard)",      "Open dual-column Theme Switcher directly from Dashboard" },
        },
      },
      {
        heading = "INSIDE THEME SWITCHER UI",
        color = "HelpSecYellow",
        items = {
          { "Tab / Shift-Tab",        "Switch between DARK and LIGHT columns without strobe flash" },
          { "h / l / Left / Right",   "Switch DARK / LIGHT column in Normal mode" },
          { "Ctrl-j / Ctrl-k / j / k","Move down / up within active column with instant live preview" },
          { "Ctrl-o",                 "Cycle synchronized glass opacity presets live inside Theme UI" },
          { "Ctrl-u",                 "Clear fuzzy search query" },
          { "Enter / Esc / q",        "Confirm & persist theme (Enter) or revert to previous (Esc/q)" },
        },
      },
      {
        heading = "TMUX, GHOSTTY & SHELL CLI",
        color = "HelpSecMauve",
        items = {
          { "Ctrl-a u",               "Open live dual-column Theme Switcher popup in Tmux" },
          { "Ctrl-a O",               "Open synchronized Opacity popup in Tmux" },
          { "Cmd+Shift+U",            "Ghostty: toggle background transparency on/off immediately" },
          { "Cmd+Shift+,",            "Ghostty: reload terminal configuration" },
          { "theme [name|--list]",    "CLI: open Theme TUI, apply palette, or list all 22 themes" },
          { "opacity [85|100|toggle]","CLI: open Opacity TUI or set glass percentage across stack" },
        },
      },
    },
  },
  {
    title = "Tmux, Hop & CLI",
    sections = {
      {
        heading = "HOP SESSION & PROJECT SWITCHER",
        color = "HelpSecGreen",
        items = {
          { "Cmd+J / Cmd+K",          "Ghostty: open Hop session & zoxide switcher popup" },
          { "Ctrl-a T",               "Tmux: open Hop switcher popup" },
          { "hop / t  (Shell CLI)",   "CLI: launch Hop switcher from zsh" },
          { "Ctrl-a / t / x / f",     "Inside Hop: All (^a), Tmux (^t), Zoxide (^x), Find dirs (^f)" },
          { "Ctrl-d  (inside Hop)",   "Inside Hop: kill selected Tmux session live" },
          { "Ctrl-j / Ctrl-k / Enter","Inside Hop: move selection down / up and switch/create session" },
        },
      },
      {
        heading = "TMUX TABS, PANES, SPLITS & RENAME",
        color = "HelpSecYellow",
        items = {
          { "Ctrl-h / j / k / l",     "Seamless focus move across both Neovim splits & Tmux panes" },
          { "Ctrl-\\",                "Jump to previous active Tmux pane / Vim split" },
          { "Ctrl-a | / Ctrl-a -",    "Split Tmux pane right (|) or below (-) in current path" },
          { "Ctrl-a c / Ctrl-a x",    "Create new Tmux tab in current path (c) or kill active pane (x)" },
          { "Ctrl-a Ctrl-p / Ctrl-n", "Switch to previous (Ctrl-p) or next (Ctrl-n) Tmux tab" },
          { "Ctrl-a 1..9",            "Jump directly to Tmux tab 1..9" },
          { "Ctrl-a H / J / K / L",   "Resize active Tmux pane Left / Down / Up / Right by 5 cells" },
          { "Ctrl-a m / Ctrl-a z",    "Toggle fullscreen zoom on active Tmux pane" },
          { "Ctrl-a , / 2xClick Tab", "Open 3-band Rename Tab modal (empty input restores auto-name)" },
          { "Ctrl-a $ / 2xClick R",   "Open 3-band Rename Session modal" },
        },
      },
      {
        heading = "TMUX COPY MODE, GHOSTTY & ZSH ALIASES",
        color = "HelpSecMauve",
        items = {
          { "Mouse Drag",             "Select text with mouse to copy directly to macOS (OSC 52)" },
          { "Ctrl-a [",               "Enter Vi copy mode (v:select, Ctrl-v:rect, y:yank, q:exit)" },
          { "Ctrl-a r / Ctrl-a ?",    "Reload tmux.conf live (r) or open this H4 Manual popup (?)" },
          { "Ctrl-a d",               "Detach from current Tmux session" },
          { "Shift+Enter",            "Ghostty: send soft newline (ESC + CR) for multi-line prompts" },
          { "ta / tat <name> / tl",   "CLI: attach Tmux (ta), attach named (tat), list sessions (tl)" },
          { "tn / tnn <name> / tk",   "CLI: new session here (tn), named (tnn), kill Tmux server (tk)" },
          { "keys / manual / lg",     "CLI: open this H4 Manual (keys/manual) or launch Lazygit (lg)" },
        },
      },
    },
  },
  {
    title = "Windows & Splits",
    sections = {
      {
        heading = "CREATE SPLITS (WORKS ON DASHBOARD & FILES)",
        color = "HelpSecGreen",
        items = {
          { "<Space>| / <Space>\\",   "Split window right (vertical split)" },
          { "<Space>sv / w| / wv",    "Split window right (alternative chords)" },
          { "Ctrl-w v",               "Split window right (native Vim chord)" },
          { "<Space>-",               "Split window below (horizontal split)" },
          { "<Space>sh / w- / ws",    "Split window below (alternative chords)" },
          { "Ctrl-w s",               "Split window below (native Vim chord)" },
        },
      },
      {
        heading = "NAVIGATE, RESIZE, ZOOM & CLOSE SPLITS",
        color = "HelpSecYellow",
        items = {
          { "Ctrl-h / j / k / l",     "Move focus left / down / up / right (crosses into Tmux panes)" },
          { "<Space>ww",              "Jump to previous / other Neovim window (Ctrl-w p)" },
          { "<Space>wd / wx / sx",    "Close active split window (Ctrl-w c)" },
          { "<Space>wm / <Space>sm",  "Toggle maximize / zoom on active split window" },
          { "<Space>w= / <Space>se",  "Equalize width and height of all splits (Ctrl-w =)" },
          { "Alt-Up / Down / Left / R","Resize split height (+2/-2) or width (-2/+2)" },
          { "Ctrl-Up / Down / L / R", "Resize split height (+2/-2) or width (-2/+2)" },
        },
      },
      {
        heading = "NEOVIM TABS",
        color = "HelpSecMauve",
        items = {
          { "<Space><Tab><Tab>",      "Create new Neovim tab (:tabnew)" },
          { "<Space><Tab>d",          "Close current Neovim tab (:tabclose)" },
          { "<Space><Tab>] / [",      "Next (]) or previous ([) Neovim tab (also ]t / [t)" },
          { "<Space><Tab>f / l",      "Jump to first (f) or last (l) Neovim tab (also [T / ]T)" },
        },
      },
    },
  },
  {
    title = "Buffers & Rail",
    sections = {
      {
        heading = "BUFFERS & FILES",
        color = "HelpSecGreen",
        items = {
          { "Shift-h / Shift-l",      "Switch to previous / next open buffer" },
          { "[b / ]b  ([B / ]B)",     "Previous / next buffer ([B first, ]B last)" },
          { "<Space>bb",              "Switch to alternate (last edited) buffer" },
          { "<Space>bd",              "Smart delete buffer without collapsing window split layout" },
          { "<Space>fn",              "Create new empty buffer (:enew)" },
          { "Ctrl-s",                 "Save file in Normal, Insert, Visual, or Select mode" },
          { "q  (in utility buffers)","Close help, checkhealth, qf, man, lspinfo buffers immediately" },
        },
      },
      {
        heading = "D2 DASHBOARD (`<Space>;` / `:Dashboard`)",
        color = "HelpSecYellow",
        items = {
          { "<Space>; / :Dashboard",  "Open frameless D2 Dashboard from anywhere" },
          { "f / r / g / e",          "On Dashboard: Find File (f), Recent (r), Grep (g), Explorer (e)" },
          { "o / u / c / ?",          "On Dashboard: Obsidian (o), Theme (u), Config (c), Manual (?)" },
          { "n / t / q",              "On Dashboard: New file (n), :Tools status (t), Quit all (q)" },
        },
      },
      {
        heading = "COMMAND RAIL (7:V7) & MANUAL",
        color = "HelpSecMauve",
        items = {
          { ": / / / ? / =",          "In-place bottom command, search, or expression rail" },
          { "Tab / Shift-Tab",        "Open & cycle upward wildmenu popup completion in `:` rail" },
          { "Ctrl-j / Ctrl-k  (in :)", "Move down / up in `:` wildmenu completion or command history" },
          { "<Space>? / :Manual",     "Open this H4 Dual-Column Workspace Manual (:Cheatsheet)" },
          { ":h workspace",           "Open plain-text Vim help reference manual" },
        },
      },
    },
  },
  {
    title = "Picker & Search",
    sections = {
      {
        heading = "SPOTLIGHT PICKER LAUNCHERS (1:V3)",
        color = "HelpSecGreen",
        items = {
          { "<Space><Space> / ff",    "Find workspace files" },
          { "<Space>fg / ft / /",     "Live ripgrep full-text search across workspace" },
          { "<Space>fw  (Norm/Vis)",  "Live ripgrep word under cursor or active visual selection" },
          { "<Space>fb / <Space>fr",  "Switch open buffers (fb) or recent files history (fr)" },
          { "<Space>fd / <Space>xX",  "Workspace diagnostics picker" },
          { "<Space>xx",              "Current buffer diagnostics picker" },
          { "<Space>fs / <Space>fS",  "LSP document symbols picker" },
          { "<Space>fk",              "Search & execute any global or buffer-local keymap" },
          { "<Space>fC",              "Search & execute any Neovim :Command" },
          { "<Space>fh",              "Search Neovim :help documentation tags" },
        },
      },
      {
        heading = "INSIDE PICKER CONTROLS",
        color = "HelpSecYellow",
        items = {
          { "Tab",                    "Toggle right-hand preview drawer (Treesitter code & high-res images)" },
          { "Ctrl-j / Ctrl-k / n / p","Move selection down / up" },
          { "Ctrl-d / Ctrl-u",        "Scroll preview drawer down / up (Ctrl-u clears input if closed)" },
          { "Alt-h / Ctrl-o (Files)", "Toggle hidden dotfiles visibility inside Find Files" },
          { "Ctrl-d  (in Buffers)",   "Close selected buffer directly inside <Space>fb picker" },
          { "Enter / Esc / q",        "Open selected item (Enter) or close picker (Esc / q)" },
        },
      },
    },
  },
  {
    title = "Explorer & Image",
    sections = {
      {
        heading = "FLOATING DUAL-COLUMN EXPLORER (2:V3)",
        color = "HelpSecGreen",
        items = {
          { "<Space>e",               "Toggle centered dual-column Miller directory card" },
          { "-",                      "Open Explorer revealing the current buffer's file" },
          { "j / k  or  Ctrl-j / k",  "Move selection down / up (focus locked inside card)" },
          { "l / Enter / Right / ^l", "Enter directory or open file in editor" },
          { "h / BS / - / Left / ^h", "Step up to parent directory" },
          { "v / s",                  "Open selected file in vertical split (v) or horizontal split (s)" },
          { "a / r / d",              "Create file or folder/ (a), Rename (r), Move to ~/.Trash (d)" },
          { "H / R",                  "Toggle dotfiles visibility (H) or refresh directory & Git (R)" },
          { "y / Y",                  "Copy relative path (y) or absolute path (Y) to clipboard" },
          { "q / Esc",                "Close Explorer card (returns to Dashboard if launched via nvim .)" },
        },
      },
      {
        heading = "NATIVE KITTY IMAGE VIEWER & INSPECTOR (V4)",
        color = "HelpSecMauve",
        items = {
          { "Open .png/.jpg/.webp/…", "Renders Retina Kitty image canvas + right-hand metadata & palette" },
          { "[ / ] / Left / Right",   "View previous / next image file in the same directory" },
          { "+ / = / - / 0",          "Zoom in (+/=), zoom out (-), or reset to auto-fit (0)" },
          { "i / Tab",                "Toggle right-hand IMAGE INSPECTOR sidebar on/off" },
          { "c",                      "Copy extracted 5 dominant #RRGGBB hex colors to clipboard" },
          { "y / Y / r",              "Copy relative (y) or absolute (Y) path, or reload from disk (r)" },
          { "o / gx / q",             "Open in macOS Preview (o/gx) or close image buffer (q)" },
        },
      },
    },
  },
  {
    title = "LSP & Completion",
    sections = {
      {
        heading = "LSP NAVIGATION & LEFT-BAR CARDS (4:V2)",
        color = "HelpSecGreen",
        items = {
          { "gd / gr / gI",           "Goto Definition (gd), References (gr), or Implementation (gI)" },
          { "gy / gt / gD",           "Goto Type Definition (gy / gt) or Declaration (gD)" },
          { "K  (2nd K focuses)",     "Hover documentation card (press K again to enter & scroll)" },
          { "gK / Ctrl-k (Insert)",   "Signature help floating card" },
          { "<Space>ca / <Space>la",  "Code Action picker (Normal & Visual modes)" },
          { "<Space>cr",              "Rename Symbol in 3-band color-block input modal" },
          { "<Space>ll",              "Run LSP CodeLens action" },
          { "<Space>cd / Ctrl-w d",   "Show line diagnostics in left-bar card" },
          { "]d / [d  (]D / [D)",     "Jump next / prev diagnostic (]D last, [D first)" },
          { "]e / [e  &  ]w / [w",    "Jump next / prev Error (e) or Warning (w)" },
          { "]q / [q  (]Q / [Q)",     "Next / prev quickfix item" },
        },
      },
      {
        heading = "COMPLETION (3:V2+V3), FORMAT & TOOLCHAIN",
        color = "HelpSecYellow",
        items = {
          { "Ctrl-Space / Ctrl-@",    "Trigger LSP or buffer word completion menu in Insert mode" },
          { "Ctrl-j / Ctrl-k",        "Next / prev completion item in popup menu" },
          { "Tab / Shift-Tab",        "Cycle completion items or jump next/prev snippet placeholder" },
          { "Enter / Ctrl-e",         "Confirm selected completion (Enter) or dismiss menu (Ctrl-e)" },
          { "<Space>cf / <Space>lf",  "Format buffer or visual selection via Conform" },
          { "<Space>uf / <Space>uh",  "Toggle format-on-save (uf) or inline LSP inlay hints (uh)" },
          { "<Space>lt / :Tools",     "Open centered Toolchain Health card (all 24 LSPs, tools & CLIs)" },
          { "<Space>lr / <Space>li",  "Restart active LSP (:lsp restart) or view LSP health (:checkhealth)" },
          { "<Space>pu / <Space>ps",  "Update plugins (:packupdate) or offline status (++offline)" },
        },
      },
    },
  },
  {
    title = "Editing & Jump",
    sections = {
      {
        heading = "MOTION, JUMP & SEARCH",
        color = "HelpSecGreen",
        items = {
          { "s + <2 chars>",          "2-character screen jump with square target badges (Norm/Vis/Op)" },
          { "gw  (Norm/Vis)",         "Search word under cursor without jumping away" },
          { "n / N",                  "Next / previous search match (always consistent direction)" },
          { "Esc  (Normal)",          "Clear active search highlights" },
          { "gx   (Norm/Vis)",        "Open URL or file path under cursor in macOS browser/app" },
        },
      },
      {
        heading = "LINES, COMMENTS, SURROUND & TREESITTER",
        color = "HelpSecYellow",
        items = {
          { "Alt-j / Alt-k",          "Move current line or visual block down / up (Norm/Ins/Vis)" },
          { "< / >  (Visual)",        "Indent visual selection left / right and keep selection active" },
          { "[<Space> / ]<Space>",    "Insert blank line above ([<Space>) or below (]<Space>) cursor" },
          { "gcc / gc",               "Toggle line comment (gcc) or motion/visual comment (gc)" },
          { "ys<motion><ch> / yss<ch>","Add surrounding pair around motion (ysiw\") or whole line (yss))" },
          { "cs<old><new> / ds<ch>",  "Change surrounding pair (cs\"') or delete surrounding pair (ds\")" },
          { "S<ch> (Vis) / ^g s (Ins)","Surround active visual selection (S) or insert surround (^g s)" },
          { "Alt-e  (Insert)",        "Autopairs fast-wrap next expression with bracket/quote" },
          { "an / in / ]n / [n",      "Treesitter AST: expand outer (an), inner (in), next/prev node (Vis/Op)" },
        },
      },
    },
  },
  {
    title = "Git & Markdown",
    sections = {
      {
        heading = "LAZYGIT & NATIVE GIT HUNKS",
        color = "HelpSecGreen",
        items = {
          { "<Space>gg / lg (CLI)",   "Open edge-to-edge fullscreen Lazygit inside Neovim (q exits)" },
          { "]h / [h",                "Jump to next / previous modified Git hunk in buffer" },
          { "<Space>hp / <Space>ghp", "Preview current Git hunk unified diff in green left-bar card" },
          { "<Space>hb / <Space>ghb", "Show Git blame commit SHA, author, timestamp & summary card" },
          { "<Space>hr / <Space>ghr", "Reset current Git hunk back to HEAD" },
        },
      },
      {
        heading = "M1 MARKDOWN LIVE PREVIEW & OBSIDIAN",
        color = "HelpSecMauve",
        items = {
          { "<Space>mp",              "Toggle M1 Markdown Live Preview on/off (opens in Raw Text by default)" },
          { ":MarkdownPreview",       "Command alias to toggle M1 Markdown Live Preview" },
          { "<Space>mx",              "Toggle `- [ ]` / `- [x]` task checkbox on current line" },
          { "<Space>mi",              "Toggle inline high-res Kitty image rendering inside Markdown" },
          { "<Space>co / :Obsidian",  "Open current Markdown note directly in Obsidian desktop app" },
          { "o  (on Dashboard)",      "Search notes inside configured Obsidian vault" },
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
          local kcol = string.format("  %-25s ", it[1])
          local d_txt = it[2]
          local max_d = math.max(18, right_w - 29)
          if fn.strdisplaywidth(d_txt) > max_d then
            d_txt = d_txt:sub(1, max_d - 1) .. "…"
          end
          local line = kcol .. d_txt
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
      local kcol = string.format("  %-25s ", it[1])
      local d_txt = it[2]
      local max_d = math.max(18, right_w - 29)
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
  local W = math.min(118, math.max(74, math.floor(vim.o.columns * 0.86)))
  local LW = 24
  local RW = W - LW
  local body_h = math.min(24, math.max(11, vim.o.lines - 6))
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
        virt_text = { { "/:Search  1-9:Chapter  q:Close  ", "HelpHdrHint" } },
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
