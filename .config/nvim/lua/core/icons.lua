-- =============================================================================
-- Native Zero-Plugin File, Directory & LSP Symbol Kind Icons
-- =============================================================================

local M = {}

local by_filename = {
  [".gitignore"] = { "󰊢", "IconPeach" },
  [".gitconfig"] = { "󰊢", "IconPeach" },
  [".zshrc"] = { "", "IconGreen" },
  [".bashrc"] = { "", "IconGreen" },
  ["brewfile"] = { "", "IconYellow" },
  ["cargo.toml"] = { "", "IconPeach" },
  ["cargo.lock"] = { "", "IconSub" },
  ["dockerfile"] = { "󰡨", "IconBlue" },
  ["docker-compose.yml"] = { "󰡨", "IconBlue" },
  ["docker-compose.yaml"] = { "󰡨", "IconBlue" },
  ["compose.yml"] = { "󰡨", "IconBlue" },
  ["compose.yaml"] = { "󰡨", "IconBlue" },
  ["go.mod"] = { "", "IconSky" },
  ["go.sum"] = { "", "IconSub" },
  ["makefile"] = { "", "IconSub" },
  ["package.json"] = { "", "IconGreen" },
  ["tsconfig.json"] = { "", "IconBlue" },
  ["readme.md"] = { "󰍔", "IconBlue" },
}

local by_ext = {
  avif = { "󰋩", "IconMauve" },
  bash = { "", "IconGreen" },
  bmp = { "󰋩", "IconMauve" },
  c = { "", "IconBlue" },
  cjs = { "", "IconYellow" },
  conf = { "", "IconSub" },
  cpp = { "", "IconBlue" },
  css = { "", "IconBlue" },
  env = { "", "IconYellow" },
  gif = { "󰋩", "IconMauve" },
  go = { "", "IconSky" },
  h = { "", "IconMauve" },
  heic = { "󰋩", "IconMauve" },
  heif = { "󰋩", "IconMauve" },
  html = { "", "IconPeach" },
  icns = { "󰋩", "IconMauve" },
  ico = { "󰋩", "IconYellow" },
  jpeg = { "󰋩", "IconMauve" },
  jpg = { "󰋩", "IconMauve" },
  js = { "", "IconYellow" },
  json = { "", "IconYellow" },
  jsonc = { "", "IconYellow" },
  jsx = { "", "IconSky" },
  lock = { "", "IconSub" },
  log = { "", "IconSub" },
  lua = { "", "IconBlue" },
  md = { "󰍔", "IconBlue" },
  mdx = { "󰍔", "IconBlue" },
  mjs = { "", "IconYellow" },
  png = { "󰋩", "IconMauve" },
  proto = { "󰆼", "IconTeal" },
  py = { "", "IconYellow" },
  rs = { "", "IconPeach" },
  scss = { "", "IconPink" },
  sh = { "", "IconGreen" },
  sql = { "", "IconBlue" },
  svg = { "󰜡", "IconYellow" },
  tif = { "󰋩", "IconMauve" },
  tiff = { "󰋩", "IconMauve" },
  toml = { "", "IconPeach" },
  ts = { "", "IconBlue" },
  tsx = { "", "IconBlue" },
  ttf = { "", "IconRed" },
  txt = { "󰈙", "IconSub" },
  vim = { "", "IconGreen" },
  webp = { "󰋩", "IconMauve" },
  yaml = { "", "IconMauve" },
  yml = { "", "IconMauve" },
  zsh = { "", "IconGreen" },
}

M.kinds = {
  Text = { "󰉿", "Text" },
  Method = { "ƒ", "Method" },
  Function = { "ƒ", "Fn" },
  Constructor = { "", "Ctor" },
  Field = { "", "Field" },
  Variable = { "𝑥", "Var" },
  Class = { "", "Class" },
  Interface = { "", "Iface" },
  Module = { "", "Mod" },
  Property = { "", "Prop" },
  Unit = { "", "Unit" },
  Value = { "󰎠", "Val" },
  Enum = { "", "Enum" },
  Keyword = { "", "Key" },
  Snippet = { "", "Snip" },
  Color = { "", "Color" },
  File = { "󰈙", "File" },
  Reference = { "", "Ref" },
  Folder = { "", "Dir" },
  EnumMember = { "", "Member" },
  Constant = { "󰏿", "Const" },
  Struct = { "󰆼", "Struct" },
  Event = { "", "Event" },
  Operator = { "", "Op" },
  TypeParameter = { "", "TParam" },
}

function M.file(path)
  local base = vim.fs.basename(path or "")
  local hit = by_filename[base:lower()]
  if hit then
    return hit[1] .. " ", hit[2]
  end
  local ext = base:match("%.([^.]+)$")
  if ext then
    local e = by_ext[ext:lower()]
    if e then
      return e[1] .. " ", e[2]
    end
  end
  return "󰈙 ", "IconSub"
end

function M.dir(is_open)
  return (is_open and " " or " "), "IconBlue"
end

return M
