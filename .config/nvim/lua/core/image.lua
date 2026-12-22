-- =============================================================================
-- Native V4 Kitty Graphics Image Viewer + Metadata & Palette Inspector
-- =============================================================================
-- Zero external plugins, zero external CLI dependencies (uses Ghostty / Kitty
-- Unicode Placeholders `U+10EEEE` + Tmux DCS passthrough + macOS `/usr/bin/sips`).
--
-- Design V4:
--   - Left Canvas  : Geometrically exact Retina-scaled image centered in buffer
--   - Right Panel  : 34-col `IMAGE INSPECTOR` (`Mantle` surface) with format,
--                    dimensions, aspect ratio, scale, byte size, timestamp,
--                    directory gallery index, and 5 extracted `#RRGGBB` dominant
--                    color swatches (`i` toggles panel; auto-hides on narrow splits)
--   - Bottom Bar   : Seamless `5:V1` `[ IMAGE ]` statusline with `[ 100% ]` zoom
--   - Controls     : `i` inspector, `+`/`-`/`0`/`1` zoom, `[` / `]` prev/next
--                    image in folder, `o` macOS QuickLook/Preview, `c` copy
--                    palette hex codes, `y`/`Y` copy path, `r` reload, `q` close.

local M = {}

local api, fn = vim.api, vim.fn
local theme = require("core.theme")
local ns = api.nvim_create_namespace("core_image_v4")

local PLACEHOLDER = fn.nr2char(0x10EEEE)

-- Official Kitty Unicode Placeholder combining diacritics (297 codepoints, 1-indexed)
local DIACRITIC_HEX = {
  0x0305, 0x030D, 0x030E, 0x0310, 0x0312, 0x033D, 0x033E, 0x033F, 0x0346, 0x034A, 0x034B, 0x034C,
  0x0350, 0x0351, 0x0352, 0x0357, 0x035B, 0x0363, 0x0364, 0x0365, 0x0366, 0x0367, 0x0368, 0x0369,
  0x036A, 0x036B, 0x036C, 0x036D, 0x036E, 0x036F, 0x0483, 0x0484, 0x0485, 0x0486, 0x0487, 0x0592,
  0x0593, 0x0594, 0x0595, 0x0597, 0x0598, 0x0599, 0x059C, 0x059D, 0x059E, 0x059F, 0x05A0, 0x05A1,
  0x05A8, 0x05A9, 0x05AB, 0x05AC, 0x05AF, 0x05C4, 0x0610, 0x0611, 0x0612, 0x0613, 0x0614, 0x0615,
  0x0616, 0x0617, 0x0657, 0x0658, 0x0659, 0x065A, 0x065B, 0x065D, 0x065E, 0x06D6, 0x06D7, 0x06D8,
  0x06D9, 0x06DA, 0x06DB, 0x06DC, 0x06DF, 0x06E0, 0x06E1, 0x06E2, 0x06E4, 0x06E7, 0x06E8, 0x06EB,
  0x06EC, 0x0730, 0x0732, 0x0733, 0x0735, 0x0736, 0x073A, 0x073D, 0x073F, 0x0740, 0x0741, 0x0743,
  0x0745, 0x0747, 0x0749, 0x074A, 0x07EB, 0x07EC, 0x07ED, 0x07EE, 0x07EF, 0x07F0, 0x07F1, 0x07F3,
  0x0816, 0x0817, 0x0818, 0x0819, 0x081B, 0x081C, 0x081D, 0x081E, 0x081F, 0x0820, 0x0821, 0x0822,
  0x0823, 0x0825, 0x0826, 0x0827, 0x0829, 0x082A, 0x082B, 0x082C, 0x082D, 0x0951, 0x0953, 0x0954,
  0x0F82, 0x0F83, 0x0F86, 0x0F87, 0x135D, 0x135E, 0x135F, 0x17DD, 0x193A, 0x1A17, 0x1A75, 0x1A76,
  0x1A77, 0x1A78, 0x1A79, 0x1A7A, 0x1A7B, 0x1A7C, 0x1B6B, 0x1B6D, 0x1B6E, 0x1B6F, 0x1B70, 0x1B71,
  0x1B72, 0x1B73, 0x1CD0, 0x1CD1, 0x1CD2, 0x1CDA, 0x1CDB, 0x1CE0, 0x1DC0, 0x1DC1, 0x1DC3, 0x1DC4,
  0x1DC5, 0x1DC6, 0x1DC7, 0x1DC8, 0x1DC9, 0x1DCB, 0x1DCC, 0x1DD1, 0x1DD2, 0x1DD3, 0x1DD4, 0x1DD5,
  0x1DD6, 0x1DD7, 0x1DD8, 0x1DD9, 0x1DDA, 0x1DDB, 0x1DDC, 0x1DDD, 0x1DDE, 0x1DDF, 0x1DE0, 0x1DE1,
  0x1DE2, 0x1DE3, 0x1DE4, 0x1DE5, 0x1DE6, 0x1DFE, 0x20D0, 0x20D1, 0x20D4, 0x20D5, 0x20D6, 0x20D7,
  0x20DB, 0x20DC, 0x20E1, 0x20E7, 0x20E9, 0x20F0, 0x2CEF, 0x2CF0, 0x2CF1, 0x2DE0, 0x2DE1, 0x2DE2,
  0x2DE3, 0x2DE4, 0x2DE5, 0x2DE6, 0x2DE7, 0x2DE8, 0x2DE9, 0x2DEA, 0x2DEB, 0x2DEC, 0x2DED, 0x2DEE,
  0x2DEF, 0x2DF0, 0x2DF1, 0x2DF2, 0x2DF3, 0x2DF4, 0x2DF5, 0x2DF6, 0x2DF7, 0x2DF8, 0x2DF9, 0x2DFA,
  0x2DFB, 0x2DFC, 0x2DFD, 0x2DFE, 0x2DFF, 0xA66F, 0xA67C, 0xA67D, 0xA6F0, 0xA6F1, 0xA8E0, 0xA8E1,
  0xA8E2, 0xA8E3, 0xA8E4, 0xA8E5, 0xA8E6, 0xA8E7, 0xA8E8, 0xA8E9, 0xA8EA, 0xA8EB, 0xA8EC, 0xA8ED,
  0xA8EE, 0xA8EF, 0xA8F0, 0xA8F1, 0xAAB0, 0xAAB2, 0xAAB3, 0xAAB7, 0xAAB8, 0xAABE, 0xAABF, 0xAAC1,
  0xFE20, 0xFE21, 0xFE22, 0xFE23, 0xFE24, 0xFE25, 0xFE26, 0x10A0F, 0x10A38, 0x1D185, 0x1D186, 0x1D187,
  0x1D188, 0x1D189, 0x1D1AA, 0x1D1AB, 0x1D1AC, 0x1D1AD, 0x1D242, 0x1D243, 0x1D244,
}

local DIACRITICS = {}
setmetatable(DIACRITICS, {
  __index = function(t, k)
    local cp = DIACRITIC_HEX[k]
    local ch = cp and fn.nr2char(cp) or ""
    rawset(t, k, ch)
    return ch
  end,
})

local IMAGE_EXTS = {
  png = true,
  jpg = true,
  jpeg = true,
  webp = true,
  gif = true,
  bmp = true,
  tif = true,
  tiff = true,
  heic = true,
  heif = true,
  ico = true,
  icns = true,
  avif = true,
}

local views = {} ---@type table<integer, table>
local inline_cache = {} ---@type table<integer, table<string, table>>
local meta_cache = {} ---@type table<string, table>
local next_seq = 0
local tmux_passthrough_ready = false
local saved_guicursor = nil
local preview_img_id = nil

local sysname = (vim.uv.os_uname() or {}).sysname
M.supported = (sysname == "Darwin") and (fn.executable("/usr/bin/sips") == 1)

function M.is_image(path)
  if not M.supported or not path or path == "" then
    return false
  end
  local ext = path:match("%.([^./]+)$")
  return ext ~= nil and IMAGE_EXTS[ext:lower()] == true
end

-- Allocate a 24-bit Image ID whose R, G, B bytes are all non-zero (1..253)
local function alloc_image_id()
  next_seq = (next_seq + 1) % (253 * 253 * 253)
  local r = 1 + (math.floor(next_seq / (253 * 253)) % 253)
  local g = 1 + (math.floor(next_seq / 253) % 253)
  local b = 1 + (next_seq % 253)
  return r * 65536 + g * 256 + b
end

local function send_kitty(params, payload)
  if #api.nvim_list_uis() == 0 then
    return
  end
  if vim.env.TMUX and not tmux_passthrough_ready then
    tmux_passthrough_ready = true
    vim.system({ "tmux", "set", "-p", "allow-passthrough", "on" })
  end

  local kv = {}
  for k, v in pairs(params) do
    kv[#kv + 1] = k .. "=" .. tostring(v)
  end
  table.sort(kv)
  local seq = "\27_G" .. table.concat(kv, ",") .. ",q=2"
  if payload and payload ~= "" then
    seq = seq .. ";" .. payload
  end
  seq = seq .. "\27\\"

  if vim.env.TMUX then
    seq = "\27Ptmux;" .. seq:gsub("\27", "\27\27") .. "\27\\"
  end
  pcall(api.nvim_ui_send, seq)
end

local function delete_kitty_id(id)
  if id then
    send_kitty({ a = "d", d = "I", i = id })
  end
end

-- Query exact Retina pixel dimensions of 1 terminal cell via `/dev/tty` TIOCGWINSZ
local ffi_ok, ffi = pcall(require, "ffi")
if ffi_ok then
  pcall(ffi.cdef, [[
    struct core_img_winsize { unsigned short ws_row, ws_col, ws_xpixel, ws_ypixel; };
    int open(const char *path, int oflag, ...);
    int close(int fd);
    int ioctl(int fd, unsigned long req, ...);
  ]])
end

local cached_cell_px = nil
local function get_cell_pixels()
  if cached_cell_px then
    return cached_cell_px[1], cached_cell_px[2]
  end
  if ffi_ok then
    local ok, cw, ch = pcall(function()
      local fd = ffi.C.open("/dev/tty", 0)
      if fd < 0 then
        return nil, nil
      end
      ---@type { ws_row: integer, ws_col: integer, ws_xpixel: integer, ws_ypixel: integer }
      local ws = ffi.new("struct core_img_winsize")
      local req = (jit and jit.os == "OSX") and 0x40087468 or 0x5413
      local ret = ffi.C.ioctl(fd, req, ws)
      ffi.C.close(fd)
      if ret == 0 and ws.ws_col > 0 and ws.ws_row > 0 and ws.ws_xpixel > 0 and ws.ws_ypixel > 0 then
        return ws.ws_xpixel / ws.ws_col, ws.ws_ypixel / ws.ws_row
      end
      return nil, nil
    end)
    if ok and cw and ch and cw > 2 and ch > 4 then
      cached_cell_px = { cw, ch }
      return cw, ch
    end
  end
  return 17.0, 46.0
end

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
  api.nvim_set_hl(0, "ImgHideCursor", { blend = 100, nocombine = true })
  vim.o.guicursor = "a:ImgHideCursor"
end

local function restore_cursor()
  if saved_guicursor then
    if vim.o.guicursor == "a:ImgHideCursor" then
      vim.o.guicursor = saved_guicursor
    end
    saved_guicursor = nil
  end
end

function M.apply_highlights()
  local c = theme.palette
  local hl = function(name, val)
    api.nvim_set_hl(0, name, val)
  end
  local bfg = c.badge_fg or c.crust
  hl("ImgInspBg",      { fg = c.text, bg = c.mantle })
  hl("ImgInspTitle",   { fg = c.sky, bg = c.mantle, bold = true })
  hl("ImgInspSec",     { fg = c.green, bg = c.mantle, bold = true })
  hl("ImgInspLabel",   { fg = c.overlay1, bg = c.mantle })
  hl("ImgInspValue",   { fg = c.text, bg = c.mantle })
  hl("ImgInspKey",     { fg = c.blue, bg = c.mantle, bold = true })
  hl("ImgInspHint",    { fg = c.subtext0, bg = c.mantle })
  hl("ImgInspSep",     { fg = c.surface2, bg = "NONE" })
  hl("StlModeImage",   { fg = bfg, bg = c.sky, bold = true })
  hl("ImgHideCursor",  { blend = 100, nocombine = true })
end

-- Fast synchronous 26-byte PNG IHDR parser (< 0.05ms, zero subprocess)
local function parse_png_header(path)
  local fd = vim.uv.fs_open(path, "r", 438)
  if not fd then
    return nil
  end
  local hdr = vim.uv.fs_read(fd, 26, 0)
  vim.uv.fs_close(fd)
  if not hdr or #hdr < 26 or hdr:sub(1, 8) ~= "\137PNG\r\n\26\n" then
    return nil
  end
  local b1, b2, b3, b4, b5, b6, b7, b8, depth, ctype = hdr:byte(17, 26)
  local w = ((b1 * 256 + b2) * 256 + b3) * 256 + b4
  local h = ((b5 * 256 + b6) * 256 + b7) * 256 + b8
  local channels = ({
    [0] = "Gray",
    [2] = "RGB",
    [3] = "Indexed",
    [4] = "Gray+A",
    [6] = "RGBA",
  })[ctype] or "RGB"
  if w > 0 and h > 0 then
    return {
      width = w,
      height = h,
      format = "PNG",
      channels = string.format("%d-bit %s", depth or 8, channels),
      png_path = path,
    }
  end
  return nil
end

local function gcd(a, b)
  while b ~= 0 do
    a, b = b, a % b
  end
  return math.max(1, a)
end

local function format_bytes(n)
  if not n or n <= 0 then
    return "0 B"
  elseif n < 1024 then
    return string.format("%d B", n)
  elseif n < 1024 * 1024 then
    return string.format("%.1f KB", n / 1024)
  else
    return string.format("%.2f MB", n / (1024 * 1024))
  end
end

local function aspect_string(w, h)
  if not w or not h or w <= 0 or h <= 0 then
    return ""
  end
  local g = gcd(w, h)
  local rw, rh = math.floor(w / g), math.floor(h / g)
  if rw <= 32 and rh <= 32 then
    return string.format("%d:%d", rw, rh)
  end
  return string.format("%.2f:1", w / h)
end

-- Async sips converter + 5-dominant-color palette extractor
local PY_ANALYZE = [[
import sys, os, json, struct, subprocess, tempfile, hashlib

src, cache_dir = sys.argv[1], sys.argv[2]
os.makedirs(cache_dir, exist_ok=True)
st = os.stat(src)
ext = os.path.splitext(src)[1].lower()
key = hashlib.sha1(f"{src}:{st.st_mtime_ns}:{st.st_size}".encode()).hexdigest()[:16]

png_path = src if ext == ".png" else os.path.join(cache_dir, key + ".png")
if png_path != src and not os.path.isfile(png_path):
    subprocess.check_call(
        ["/usr/bin/sips", "-s", "format", "png", src, "--out", png_path],
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    )

info_out = subprocess.check_output(
    ["/usr/bin/sips", "-g", "pixelWidth", "-g", "pixelHeight", "-g", "format",
     "-g", "hasAlpha", "-g", "bitsPerSample", "-g", "space", src],
    text=True, stderr=subprocess.DEVNULL,
)
kv = {}
for line in info_out.splitlines():
    if ":" in line:
        k, v = line.split(":", 1)
        kv[k.strip()] = v.strip()

w = int(kv.get("pixelWidth", "0") or 0)
h = int(kv.get("pixelHeight", "0") or 0)
fmt = (kv.get("format") or ext.lstrip(".")).upper()
bits = kv.get("bitsPerSample") or "8"
space = kv.get("space") or "RGB"
alpha = kv.get("hasAlpha") == "yes"
chan = f"{bits}-bit {'RGBA' if (alpha and space == 'RGB') else space}"

palette = []
with tempfile.TemporaryDirectory() as td:
    bmp_p = os.path.join(td, "t.bmp")
    rc = subprocess.call(
        ["/usr/bin/sips", "-z", "32", "32", "-s", "format", "bmp", png_path, "--out", bmp_p],
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    )
    if rc == 0 and os.path.isfile(bmp_p):
        data = open(bmp_p, "rb").read()
        if len(data) > 54 and data[:2] == b"BM":
            off = struct.unpack_from("<I", data, 10)[0]
            bw, bh = struct.unpack_from("<ii", data, 18)
            bpp = struct.unpack_from("<H", data, 28)[0]
            step = max(3, bpp // 8)
            absh = abs(bh)
            stride = ((bw * step + 3) // 4) * 4
            buckets = {}
            for y in range(absh):
                row_off = off + y * stride
                for x in range(bw):
                    p = row_off + x * step
                    if p + 3 <= len(data):
                        b, g, r = data[p], data[p + 1], data[p + 2]
                        qr, qg, qb = (r >> 3) << 3, (g >> 3) << 3, (b >> 3) << 3
                        k = (qr, qg, qb)
                        cnt, sr, sg, sb = buckets.get(k, (0, 0, 0, 0))
                        buckets[k] = (cnt + 1, sr + r, sg + g, sb + b)
            ranked = sorted(buckets.values(), key=lambda t: t[0], reverse=True)
            chosen = []
            for cnt, sr, sg, sb in ranked:
                ar, ag, ab = sr // cnt, sg // cnt, sb // cnt
                if all(((ar - cr) ** 2 + (ag - cg) ** 2 + (ab - cb) ** 2) >= 1400 for cr, cg, cb in chosen):
                    chosen.append((ar, ag, ab))
                    palette.append(f"#{ar:02X}{ag:02X}{ab:02X}")
                    if len(palette) >= 5:
                        break

print(json.dumps({
    "width": w, "height": h, "format": fmt, "channels": chan,
    "png_path": png_path, "palette": palette,
}))
]]

local function analyze_async(src_path, on_done)
  local st = vim.uv.fs_stat(src_path)
  local cache_key = src_path .. ":" .. tostring(st and st.mtime.sec or 0) .. ":" .. tostring(st and st.size or 0)
  if meta_cache[cache_key] then
    on_done(meta_cache[cache_key])
    return
  end
  local cache_dir = fn.stdpath("cache") .. "/image_v4"
  vim.system({ "python3", "-c", PY_ANALYZE, src_path, cache_dir }, { text = true }, function(res)
    vim.schedule(function()
      if res.code == 0 and res.stdout then
        local ok, decoded = pcall(vim.json.decode, vim.trim(res.stdout))
        if ok and type(decoded) == "table" and (decoded.width or 0) > 0 then
          meta_cache[cache_key] = decoded
          on_done(decoded)
          return
        end
      end
      on_done(nil)
    end)
  end)
end

local function sibling_images(filepath)
  local dir = vim.fs.dirname(filepath)
  local cur_name = vim.fs.basename(filepath)
  local list = {}
  local handle = vim.uv.fs_scandir(dir)
  if handle then
    while true do
      local name, ftype = vim.uv.fs_scandir_next(handle)
      if not name then
        break
      end
      if (ftype == "file" or ftype == "link") and M.is_image(name) then
        list[#list + 1] = name
      end
    end
  end
  table.sort(list, function(a, b)
    return a:lower() < b:lower()
  end)
  local idx = 1
  for i, name in ipairs(list) do
    if name == cur_name then
      idx = i
      break
    end
  end
  return dir, list, idx
end

local function build_placeholder_rows(cols, rows)
  local out = {}
  local w = math.min(#DIACRITIC_HEX, math.max(1, cols))
  local h = math.min(#DIACRITIC_HEX, math.max(1, rows))
  for r = 1, h do
    local dr = DIACRITICS[r]
    local row_chunks = {}
    for c = 1, w do
      row_chunks[#row_chunks + 1] = PLACEHOLDER .. dr .. DIACRITICS[c]
    end
    out[r] = table.concat(row_chunks)
  end
  return out
end

local function fit_image_cells(img_w, img_h, avail_cols, avail_rows, zoom)
  local cell_w, cell_h = get_cell_pixels()
  local pad_cols = math.max(2, avail_cols - 4)
  local pad_rows = math.max(2, avail_rows - 2)
  local nat_cols = math.max(1.0, img_w / cell_w)
  local nat_rows = math.max(1.0, img_h / cell_h)
  local fit_scale = math.min(1.0, pad_cols / nat_cols, pad_rows / nat_rows)
  local eff_scale = fit_scale * (zoom or 1.0)

  local max_c = math.min(#DIACRITIC_HEX, math.max(1, avail_cols - 2))
  local max_r = math.min(#DIACRITIC_HEX, math.max(1, avail_rows - 2))
  if eff_scale * nat_cols > max_c or eff_scale * nat_rows > max_r then
    eff_scale = math.min(max_c / nat_cols, max_r / nat_rows)
  end

  local cols = math.max(1, math.min(max_c, math.floor(nat_cols * eff_scale + 0.5)))
  local rows = math.max(1, math.min(max_r, math.floor(nat_rows * eff_scale + 0.5)))
  local pct = math.max(1, math.floor(eff_scale * 100 + 0.5))
  return cols, rows, pct
end

local function truncate_str(s, max_w)
  if fn.strdisplaywidth(s) <= max_w then
    return s
  end
  if max_w <= 4 then
    return s:sub(1, max_w)
  end
  local head = math.floor((max_w - 1) * 0.55)
  local tail = max_w - 1 - head
  return s:sub(1, head) .. "…" .. s:sub(-tail)
end

local function pad_right(s, width)
  local dw = fn.strdisplaywidth(s)
  if dw >= width then
    return truncate_str(s, width)
  end
  return s .. string.rep(" ", width - dw)
end

local function apply_image_win_opts(win)
  if not api.nvim_win_is_valid(win) then
    return
  end
  vim.wo[win].number = false
  vim.wo[win].relativenumber = false
  vim.wo[win].signcolumn = "no"
  vim.wo[win].cursorline = false
  vim.wo[win].cursorcolumn = false
  vim.wo[win].foldcolumn = "0"
  vim.wo[win].spell = false
  vim.wo[win].list = false
  vim.wo[win].wrap = false
end

function M.render_buf(buf)
  local v = views[buf]
  if not v or not api.nvim_buf_is_valid(buf) then
    return
  end
  local win = fn.bufwinid(buf)
  if win == -1 or not api.nvim_win_is_valid(win) then
    return
  end

  M.apply_highlights()
  apply_image_win_opts(win)
  vim.o.laststatus = 3

  local win_w = api.nvim_win_get_width(win)
  local win_h = api.nvim_win_get_height(win)
  local insp_w = 34
  local show_insp = v.show_inspector and (win_w >= 74)
  local canvas_w = show_insp and (win_w - insp_w - 1) or win_w

  local meta = v.meta
  local lines = {}
  local marks = {}

  -- Build right-hand V4 IMAGE INSPECTOR rows
  local insp_rows = {}
  local insp_marks = {}
  if show_insp then
    local val_w = insp_w - 13
    local function push_kv(lbl, val, val_hl)
      local r_idx = #insp_rows + 1
      local prefix = string.format("  %-9s ", lbl)
      local v_txt = truncate_str(val or "—", val_w)
      insp_rows[r_idx] = pad_right(prefix .. v_txt, insp_w)
      insp_marks[#insp_marks + 1] = { r = r_idx, s = 2, e = 11, hl = "ImgInspLabel" }
      insp_marks[#insp_marks + 1] = { r = r_idx, s = 12, e = 12 + #v_txt, hl = val_hl or "ImgInspValue" }
    end

    local function push_heading(title, hl_group)
      local r_idx = #insp_rows + 1
      insp_rows[r_idx] = pad_right("  " .. title, insp_w)
      insp_marks[#insp_marks + 1] = { r = r_idx, s = 2, e = 2 + #title, hl = hl_group }
    end

    insp_rows[1] = string.rep(" ", insp_w)
    push_heading("IMAGE INSPECTOR", "ImgInspTitle")
    insp_rows[#insp_rows + 1] = string.rep(" ", insp_w)

    local base_name = vim.fs.basename(v.path)
    local dir_short = fn.fnamemodify(vim.fs.dirname(v.path), ":~")
    push_kv("File", base_name)
    push_kv("Folder", dir_short)

    if meta and meta.width and meta.height then
      local ratio = aspect_string(meta.width, meta.height)
      push_kv("Format", (meta.format or "IMG") .. " (" .. (meta.channels or "RGB") .. ")")
      push_kv("Size", string.format("%d × %d (%s)", meta.width, meta.height, ratio))
      push_kv("Scale", string.format("%d%% (%d%% zoom)", v.scale_pct or 100, math.floor(v.zoom * 100 + 0.5)))
    else
      push_kv("Status", v.err or "Decoding image…")
    end

    push_kv("Bytes", format_bytes(v.bytes))
    push_kv("Modified", v.mtime_str or "—")
    push_kv("Gallery", string.format("%d / %d in folder", v.sib_idx or 1, v.sib_total or 1))

    insp_rows[#insp_rows + 1] = string.rep(" ", insp_w)
    push_heading("PALETTE", "ImgInspSec")

    local pal = meta and meta.palette or nil
    if pal and #pal > 0 then
      local c_bg = theme.palette.mantle
      for i = 1, #pal, 2 do
        local r_idx = #insp_rows + 1
        local h1 = pal[i]
        local h2 = pal[i + 1]
        local hl1 = "ImgSwatch_" .. h1:sub(2)
        api.nvim_set_hl(0, hl1, { fg = h1, bg = c_bg, bold = true })
        if h2 then
          local hl2 = "ImgSwatch_" .. h2:sub(2)
          api.nvim_set_hl(0, hl2, { fg = h2, bg = c_bg, bold = true })
          local txt = string.format("  ██ %-9s ██ %s", h1, h2)
          insp_rows[r_idx] = pad_right(txt, insp_w)
          local s1_end = 2 + #"██"
          local h2_start = s1_end + 10
          local s2_end = h2_start + #"██"
          insp_marks[#insp_marks + 1] = { r = r_idx, s = 2, e = s1_end, hl = hl1 }
          insp_marks[#insp_marks + 1] = { r = r_idx, s = h2_start, e = s2_end, hl = hl2 }
        else
          local txt = string.format("  ██ %s", h1)
          insp_rows[r_idx] = pad_right(txt, insp_w)
          insp_marks[#insp_marks + 1] = { r = r_idx, s = 2, e = 2 + #"██", hl = hl1 }
        end
      end
    else
      local r_idx = #insp_rows + 1
      local msg = meta and "  Sampling colors…" or "  —"
      insp_rows[r_idx] = pad_right(msg, insp_w)
      insp_marks[#insp_marks + 1] = { r = r_idx, s = 0, e = #insp_rows[r_idx], hl = "ImgInspLabel" }
    end

    insp_rows[#insp_rows + 1] = string.rep(" ", insp_w)
    push_heading("CONTROLS", "ImgInspSec")
    local ctrls = {
      { "[ / ]",     "Prev / next image" },
      { "+ / - / 0", "Zoom in / out / fit" },
      { "i",         "Toggle inspector" },
      { "c / y",     "Copy palette / path" },
      { "o",         "Open in macOS" },
      { "q",         "Close image" },
    }
    for _, ct in ipairs(ctrls) do
      local r_idx = #insp_rows + 1
      local kp = string.format("  %-10s ", ct[1])
      insp_rows[r_idx] = pad_right(kp .. ct[2], insp_w)
      insp_marks[#insp_marks + 1] = { r = r_idx, s = 2, e = 12, hl = "ImgInspKey" }
      insp_marks[#insp_marks + 1] = { r = r_idx, s = 13, e = #insp_rows[r_idx], hl = "ImgInspHint" }
    end
  end

  -- Upload & place Kitty image if metadata & PNG file are ready
  local ph_rows = nil
  local img_cols, img_rows = 0, 0
  local top_pad, left_pad = 0, 0

  if meta and meta.png_path and meta.width and meta.height then
    img_cols, img_rows, v.scale_pct = fit_image_cells(meta.width, meta.height, canvas_w, win_h, v.zoom)
    vim.b[buf].image_scale = string.format("%d%%", v.scale_pct)
    vim.b[buf].image_summary = string.format("%d×%d · %s · %s", meta.width, meta.height, meta.format or "IMG", format_bytes(v.bytes))

    if show_insp and insp_rows[8] then
      -- Refresh Scale row text now that exact fit percentage is computed
      local sc_val = truncate_str(string.format("%d%% (%d×%d cells)", v.scale_pct, img_cols, img_rows), insp_w - 13)
      insp_rows[8] = pad_right(string.format("  %-9s ", "Scale") .. sc_val, insp_w)
    end

    if v.uploaded_file ~= meta.png_path then
      delete_kitty_id(v.img_id)
      v.img_id = alloc_image_id()
      v.uploaded_file = meta.png_path
      v.placed_cols, v.placed_rows = 0, 0
      send_kitty({ f = 100, t = "f", i = v.img_id }, vim.base64.encode(meta.png_path))
    end

    if v.placed_cols ~= img_cols or v.placed_rows ~= img_rows then
      v.placed_cols, v.placed_rows = img_cols, img_rows
      send_kitty({
        a = "p",
        U = 1,
        C = 1,
        i = v.img_id,
        c = img_cols,
        r = img_rows,
      })
    end

    local img_hl = "KittyImg_" .. v.img_id
    api.nvim_set_hl(0, img_hl, {
      fg = string.format("#%06x", v.img_id),
      nocombine = true,
    })
    v.img_hl = img_hl
    ph_rows = build_placeholder_rows(img_cols, img_rows)
    top_pad = math.max(0, math.floor((win_h - img_rows) / 2))
    left_pad = math.max(0, math.floor((canvas_w - img_cols) / 2))
  end

  local total_rows = math.max(win_h, show_insp and #insp_rows or 1)
  local blank_canvas = string.rep(" ", canvas_w)

  for r = 1, total_rows do
    local left_str = blank_canvas
    local img_byte_s, img_byte_e = nil, nil

    if ph_rows then
      local ir = r - top_pad
      if ir >= 1 and ir <= img_rows then
        local rpad = math.max(0, canvas_w - left_pad - img_cols)
        local l_sp = string.rep(" ", left_pad)
        local ph_s = ph_rows[ir]
        left_str = l_sp .. ph_s .. string.rep(" ", rpad)
        img_byte_s = #l_sp
        img_byte_e = #l_sp + #ph_s
      end
    elseif r == math.floor(win_h / 2) then
      local msg = v.err and ("  " .. v.err) or "  Loading image…"
      left_str = pad_right(string.rep(" ", math.max(2, math.floor((canvas_w - #msg) / 2))) .. msg, canvas_w)
    end

    if show_insp then
      local sep = "│"
      local r_str = insp_rows[r] or string.rep(" ", insp_w)
      local full = left_str .. sep .. r_str
      lines[r] = full
      local sep_s = #left_str
      local insp_s = sep_s + #sep
      marks[#marks + 1] = { r = r - 1, s = sep_s, e = insp_s, hl = "ImgInspSep", prio = 110 }
      marks[#marks + 1] = { r = r - 1, s = insp_s, e = #full, hl = "ImgInspBg", prio = 100, eol = true }
    else
      lines[r] = left_str
    end

    if img_byte_s and img_byte_e and v.img_hl then
      marks[#marks + 1] = { r = r - 1, s = img_byte_s, e = img_byte_e, hl = v.img_hl, prio = 200 }
    end
  end

  if show_insp then
    local blank_left_bytes = nil
    for _, im in ipairs(insp_marks) do
      local line_txt = lines[im.r]
      if line_txt then
        -- Inspector starts right after `│` separator at the end of `left_str`
        local insp_offset = #line_txt - #(insp_rows[im.r] or string.rep(" ", insp_w))
        blank_left_bytes = insp_offset
        marks[#marks + 1] = {
          r = im.r - 1,
          s = blank_left_bytes + im.s,
          e = math.min(#line_txt, blank_left_bytes + im.e),
          hl = im.hl,
          prio = 150,
        }
      end
    end
  end

  vim.bo[buf].modifiable = true
  api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  api.nvim_buf_clear_namespace(buf, ns, 0, -1)

  for _, m in ipairs(marks) do
    api.nvim_buf_set_extmark(buf, ns, m.r, m.s, {
      end_row = m.r,
      end_col = m.e,
      hl_group = m.hl,
      hl_eol = m.eol or false,
      priority = m.prio or 120,
    })
  end

  api.nvim_win_call(win, function()
    fn.winrestview({ topline = 1, leftcol = 0, lnum = 1, col = 0 })
  end)
end

local function attach_keymaps(buf)
  local kopts = { buffer = buf, silent = true, nowait = true }

  local function zoom_by(factor, reset)
    local v = views[buf]
    if not v then
      return
    end
    if reset then
      v.zoom = reset
    else
      v.zoom = math.max(0.2, math.min(4.0, v.zoom * factor))
    end
    M.render_buf(buf)
  end

  local function step_sibling(delta)
    local v = views[buf]
    if not v then
      return
    end
    local dir, list, idx = sibling_images(v.path)
    if #list <= 1 then
      vim.notify("Only 1 image in " .. fn.fnamemodify(dir, ":~"), vim.log.levels.INFO)
      return
    end
    local next_idx = ((idx - 1 + delta) % #list) + 1
    local target = dir .. "/" .. list[next_idx]
    vim.cmd("edit " .. fn.fnameescape(target))
  end

  vim.keymap.set("n", "i", function()
    local v = views[buf]
    if v then
      v.show_inspector = not v.show_inspector
      M.render_buf(buf)
    end
  end, kopts)
  vim.keymap.set("n", "<Tab>", function()
    local v = views[buf]
    if v then
      v.show_inspector = not v.show_inspector
      M.render_buf(buf)
    end
  end, kopts)

  vim.keymap.set("n", "+", function() zoom_by(1.25) end, kopts)
  vim.keymap.set("n", "=", function() zoom_by(1.25) end, kopts)
  vim.keymap.set("n", "-", function() zoom_by(0.8) end, kopts)
  vim.keymap.set("n", "0", function() zoom_by(1.0, 1.0) end, kopts)
  vim.keymap.set("n", "]", function() step_sibling(1) end, kopts)
  vim.keymap.set("n", "[", function() step_sibling(-1) end, kopts)
  vim.keymap.set("n", "<Right>", function() step_sibling(1) end, kopts)
  vim.keymap.set("n", "<Left>", function() step_sibling(-1) end, kopts)

  vim.keymap.set("n", "o", function()
    local v = views[buf]
    if v and vim.ui.open then
      vim.ui.open(v.path)
    end
  end, kopts)
  vim.keymap.set("n", "gx", function()
    local v = views[buf]
    if v and vim.ui.open then
      vim.ui.open(v.path)
    end
  end, kopts)

  vim.keymap.set("n", "c", function()
    local v = views[buf]
    local pal = v and v.meta and v.meta.palette
    if pal and #pal > 0 then
      local joined = table.concat(pal, " ")
      fn.setreg("+", joined)
      vim.notify("Copied palette: " .. joined)
    else
      vim.notify("Palette not ready yet", vim.log.levels.INFO)
    end
  end, kopts)

  vim.keymap.set("n", "y", function()
    local v = views[buf]
    if v then
      local rel = fn.fnamemodify(v.path, ":~:.")
      fn.setreg("+", rel)
      vim.notify("Copied: " .. rel)
    end
  end, kopts)

  vim.keymap.set("n", "Y", function()
    local v = views[buf]
    if v then
      fn.setreg("+", v.path)
      vim.notify("Copied: " .. v.path)
    end
  end, kopts)

  vim.keymap.set("n", "r", function()
    local v = views[buf]
    if v then
      M.open_in_buf(buf, v.path, true)
    end
  end, kopts)

  vim.keymap.set("n", "q", function()
    if #api.nvim_tabpage_list_wins(0) > 1 then
      local normal_wins = 0
      for _, w in ipairs(api.nvim_tabpage_list_wins(0)) do
        if api.nvim_win_get_config(w).relative == "" then
          normal_wins = normal_wins + 1
        end
      end
      if normal_wins > 1 then
        vim.cmd("close")
        return
      end
    end
    require("core.explorer").bufdelete(buf)
  end, kopts)

  for _, sk in ipairs({
    "<ScrollWheelUp>", "<ScrollWheelDown>", "<ScrollWheelLeft>", "<ScrollWheelRight>",
    "<C-e>", "<C-y>", "<C-d>", "<C-u>", "<C-f>", "<C-b>",
  }) do
    vim.keymap.set("n", sk, "<Nop>", kopts)
  end
end

function M.open_in_buf(buf, raw_path, force_reload)
  local path = vim.uv.fs_realpath(raw_path) or fn.fnamemodify(raw_path, ":p")
  local st = vim.uv.fs_stat(path)

  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "hide"
  vim.bo[buf].buflisted = true
  vim.bo[buf].swapfile = false
  vim.bo[buf].modifiable = false
  vim.bo[buf].undolevels = -1
  vim.bo[buf].filetype = "image"

  local prev = views[buf]
  if prev and force_reload then
    delete_kitty_id(prev.img_id)
  end

  local _, sib_list, sib_idx = sibling_images(path)
  local fast_meta = (not force_reload) and parse_png_header(path) or nil

  views[buf] = {
    path = path,
    bytes = st and st.size or 0,
    mtime_str = (st and st.mtime and st.mtime.sec) and tostring(os.date("%Y-%m-%d %H:%M", st.mtime.sec)) or "—",
    sib_idx = sib_idx,
    sib_total = #sib_list,
    zoom = (prev and not force_reload) and prev.zoom or 1.0,
    show_inspector = (prev ~= nil) and prev.show_inspector or true,
    meta = fast_meta,
    img_id = nil,
    uploaded_file = nil,
    placed_cols = 0,
    placed_rows = 0,
    scale_pct = 100,
    err = (not st) and "Image file not found" or nil,
  }

  attach_keymaps(buf)
  if api.nvim_get_current_buf() == buf then
    hide_cursor()
  end
  M.render_buf(buf)

  if st then
    analyze_async(path, function(full_meta)
      local cur = views[buf]
      if not cur or cur.path ~= path or not api.nvim_buf_is_valid(buf) then
        return
      end
      if full_meta then
        cur.meta = full_meta
      elseif not cur.meta then
        cur.err = "Unsupported or corrupted image file"
      end
      M.render_buf(buf)
    end)
  end
end

-- Inline Markdown Image Helper (cached per buffer so cursor moves never flicker)
function M.clear_inline_buf(buf)
  local bcache = inline_cache[buf]
  if not bcache then
    return
  end
  for _, entry in pairs(bcache) do
    delete_kitty_id(entry.img_id)
  end
  inline_cache[buf] = nil
end

function M.ensure_inline(buf, raw_path, max_cols, max_rows, on_ready)
  if not M.supported then
    return nil
  end
  local path = vim.uv.fs_realpath(raw_path) or fn.fnamemodify(raw_path, ":p")
  local st = vim.uv.fs_stat(path)
  if not st or st.type ~= "file" then
    return nil
  end
  inline_cache[buf] = inline_cache[buf] or {}
  local bcache = inline_cache[buf]
  local key = string.format("%s:%d:%d:%d", path, st.mtime.sec or 0, max_cols, max_rows)
  if bcache[key] and bcache[key].ready then
    return bcache[key]
  end

  local function finalize(meta)
    if not meta or not meta.png_path or not meta.width or not meta.height or not api.nvim_buf_is_valid(buf) then
      return nil
    end
    local cols, rows, pct = fit_image_cells(meta.width, meta.height, max_cols, max_rows, 1.0)
    local existing = bcache[key]
    local id = existing and existing.img_id or alloc_image_id()
    if not existing or not existing.uploaded then
      send_kitty({ f = 100, t = "f", i = id }, vim.base64.encode(meta.png_path))
    end
    send_kitty({ a = "p", U = 1, C = 1, i = id, c = cols, r = rows })
    local hl = "KittyInline_" .. id
    api.nvim_set_hl(0, hl, { fg = string.format("#%06x", id), nocombine = true })
    local entry = {
      ready = true,
      uploaded = true,
      img_id = id,
      cols = cols,
      rows = rows,
      hl = hl,
      ph_rows = build_placeholder_rows(cols, rows),
      caption = string.format("%d×%d · %s · %d%%", meta.width, meta.height, meta.format or "IMG", pct),
    }
    bcache[key] = entry
    return entry
  end

  local fast = parse_png_header(path)
  if fast then
    return finalize(fast)
  end

  if not bcache[key] then
    bcache[key] = { ready = false }
    analyze_async(path, function(full)
      if not inline_cache[buf] then
        return
      end
      local built = finalize(full)
      if built and on_ready then
        on_ready()
      end
    end)
  end
  return nil
end

-- Picker `Tab` Drawer High-Res Image Preview Integration
function M.clear_preview()
  if preview_img_id then
    delete_kitty_id(preview_img_id)
    preview_img_id = nil
  end
end

function M.render_preview(buf, win, raw_path)
  if not M.supported or not api.nvim_buf_is_valid(buf) or not api.nvim_win_is_valid(win) then
    return
  end
  M.clear_preview()
  vim.treesitter.stop(buf)
  vim.wo[win].number = false
  vim.wo[win].relativenumber = false
  vim.wo[win].cursorline = false
  vim.wo[win].wrap = false

  local path = vim.uv.fs_realpath(raw_path) or fn.fnamemodify(raw_path, ":p")
  local st = vim.uv.fs_stat(path)

  local function draw(meta)
    if not api.nvim_buf_is_valid(buf) or not api.nvim_win_is_valid(win) then
      return
    end
    local ww = api.nvim_win_get_width(win)
    local wh = api.nvim_win_get_height(win)
    if not meta or not meta.png_path or not meta.width or not meta.height then
      vim.bo[buf].modifiable = true
      api.nvim_buf_set_lines(buf, 0, -1, false, { "", "  Loading image preview…" })
      vim.bo[buf].modifiable = false
      return
    end

    local cols, rows, pct = fit_image_cells(meta.width, meta.height, ww, math.max(3, wh - 2), 1.0)
    local id = alloc_image_id()
    preview_img_id = id
    send_kitty({ f = 100, t = "f", i = id }, vim.base64.encode(meta.png_path))
    send_kitty({ a = "p", U = 1, C = 1, i = id, c = cols, r = rows })

    local hl = "KittyPreview_" .. id
    api.nvim_set_hl(0, hl, { fg = string.format("#%06x", id), nocombine = true })
    local ph = build_placeholder_rows(cols, rows)
    local top_p = math.max(0, math.floor((wh - 2 - rows) / 2))
    local left_p = string.rep(" ", math.max(1, math.floor((ww - cols) / 2)))

    local lines = {}
    local pmarks = {}
    for _ = 1, top_p do
      lines[#lines + 1] = ""
    end
    for i = 1, rows do
      lines[#lines + 1] = left_p .. ph[i]
      pmarks[#pmarks + 1] = { r = #lines - 1, s = #left_p, e = #left_p + #ph[i], hl = hl }
    end
    lines[#lines + 1] = ""
    local cap = string.format(
      "%d×%d · %s · %s · %d%%",
      meta.width,
      meta.height,
      meta.format or "IMG",
      format_bytes(st and st.size or 0),
      pct
    )
    local cap_pad = string.rep(" ", math.max(1, math.floor((ww - fn.strdisplaywidth(cap)) / 2)))
    lines[#lines + 1] = cap_pad .. cap
    pmarks[#pmarks + 1] = { r = #lines - 1, s = #cap_pad, e = #cap_pad + #cap, hl = "Comment" }

    vim.bo[buf].modifiable = true
    api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false
    api.nvim_buf_clear_namespace(buf, ns, 0, -1)
    for _, m in ipairs(pmarks) do
      api.nvim_buf_set_extmark(buf, ns, m.r, m.s, {
        end_row = m.r,
        end_col = m.e,
        hl_group = m.hl,
        priority = 180,
      })
    end
  end

  local fast = parse_png_header(path)
  if fast then
    draw(fast)
  else
    draw(nil)
    analyze_async(path, function(full)
      if full then
        draw(full)
      end
    end)
  end
end

function M.setup()
  if not M.supported then
    return
  end
  M.apply_highlights()
  local aug = api.nvim_create_augroup("core_image_v4", { clear = true })

  local patterns = {}
  for ext, _ in pairs(IMAGE_EXTS) do
    patterns[#patterns + 1] = "*." .. ext
    patterns[#patterns + 1] = "*." .. ext:upper()
  end

  api.nvim_create_autocmd("BufReadCmd", {
    group = aug,
    pattern = patterns,
    callback = function(ev)
      M.open_in_buf(ev.buf, ev.match, false)
    end,
  })

  api.nvim_create_autocmd("ColorScheme", {
    group = aug,
    callback = function()
      M.apply_highlights()
      for buf, _ in pairs(views) do
        if api.nvim_buf_is_valid(buf) then
          M.render_buf(buf)
        end
      end
    end,
  })

  api.nvim_create_autocmd({ "VimResized", "WinResized" }, {
    group = aug,
    callback = function()
      cached_cell_px = nil
      for buf, _ in pairs(views) do
        if api.nvim_buf_is_valid(buf) and fn.bufwinid(buf) ~= -1 then
          M.render_buf(buf)
        end
      end
    end,
  })

  api.nvim_create_autocmd({ "BufWinEnter", "BufEnter", "WinEnter", "CmdlineLeave" }, {
    group = aug,
    callback = function()
      local b = api.nvim_get_current_buf()
      if views[b] then
        hide_cursor()
        vim.schedule(function()
          if api.nvim_buf_is_valid(b) then
            M.render_buf(b)
          end
        end)
      end
    end,
  })

  api.nvim_create_autocmd({ "BufLeave", "WinLeave", "CmdlineEnter", "VimLeavePre" }, {
    group = aug,
    callback = restore_cursor,
  })

  api.nvim_create_autocmd("BufWipeout", {
    group = aug,
    callback = function(ev)
      local v = views[ev.buf]
      if v then
        delete_kitty_id(v.img_id)
        views[ev.buf] = nil
      end
      M.clear_inline_buf(ev.buf)
    end,
  })
end

return M
