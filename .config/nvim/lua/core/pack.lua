-- =============================================================================
-- Native Declarative Lazy-Loader on Top of Neovim 0.13 `vim.pack`
-- =============================================================================
-- Zero external package manager. Uses `vim.pack.add` for parallel blobless
-- installs & `nvim-pack-lock.json` locking, while deferring `:packadd` until
-- the declared `event`, `ft`, `cmd`, `keys`, or `defer` trigger fires.

local M = {}

local entries = {}   --- @type table<string, table>
local order = {}     --- @type string[]
local loaded = {}    --- @type table<string, boolean>

local function to_list(val)
  if val == nil then
    return {}
  end
  return type(val) == "table" and val or { val }
end

local function normalize_spec(raw)
  if type(raw) == "string" then
    raw = { raw }
  end
  if raw.enabled == false then
    return nil
  end
  local repo = raw.src or raw[1]
  assert(type(repo) == "string", "Plugin spec requires repository string or `src`")
  local src = repo:match("^https?://") and repo or ("https://github.com/" .. repo)
  local name = raw.name or src:match("([^/]+)%.git$") or src:match("([^/]+)$")
  local is_lazy = raw.lazy
  if is_lazy == nil then
    is_lazy = (raw.event ~= nil or raw.ft ~= nil or raw.cmd ~= nil or raw.keys ~= nil or raw.defer == true)
  end
  return {
    name = name,
    src = src,
    version = raw.version,
    lazy = is_lazy,
    priority = raw.priority or 50,
    dependencies = to_list(raw.dependencies),
    event = to_list(raw.event),
    ft = to_list(raw.ft),
    cmd = to_list(raw.cmd),
    keys = to_list(raw.keys),
    defer = raw.defer == true,
    init = raw.init,
    config = raw.config,
    build = raw.build,
    path = nil,
  }
end

local function register(raw)
  local entry = normalize_spec(raw)
  if not entry then
    return nil
  end
  local dep_names = {}
  for _, dep in ipairs(entry.dependencies) do
    if type(dep) == "table" or (type(dep) == "string" and dep:find("/")) then
      local dn = register(dep)
      if dn then
        dep_names[#dep_names + 1] = dn
      end
    elseif type(dep) == "string" then
      dep_names[#dep_names + 1] = dep
    end
  end
  entry.dependencies = dep_names
  if not entries[entry.name] then
    entries[entry.name] = entry
    order[#order + 1] = entry.name
  end
  return entry.name
end

function M.load(name)
  if loaded[name] then
    return
  end
  local entry = entries[name]
  if not entry then
    return
  end
  loaded[name] = true

  for _, dep_name in ipairs(entry.dependencies) do
    M.load(dep_name)
  end

  vim.cmd.packadd({ vim.fn.escape(entry.name, " "), bang = false, magic = { file = false } })

  if vim.v.vim_did_enter == 1 and entry.path then
    local after_files = vim.fn.glob(entry.path .. "/after/plugin/**/*.{vim,lua}", false, true)
    for _, f in ipairs(after_files) do
      vim.cmd.source({ f, magic = { file = false } })
    end
  end

  if entry.config then
    entry.config()
  end
end

local function setup_triggers(entry)
  local aug = vim.api.nvim_create_augroup("pack_lazy_" .. entry.name, { clear = true })

  if #entry.event > 0 then
    vim.api.nvim_create_autocmd(entry.event, {
      group = aug,
      once = true,
      callback = function()
        M.load(entry.name)
      end,
    })
  end

  if #entry.ft > 0 then
    vim.api.nvim_create_autocmd("FileType", {
      group = aug,
      pattern = entry.ft,
      once = true,
      callback = function(ev)
        M.load(entry.name)
        vim.api.nvim_exec_autocmds("FileType", { buffer = ev.buf, modeline = false })
      end,
    })
  end

  for _, cmd_name in ipairs(entry.cmd) do
    vim.api.nvim_create_user_command(cmd_name, function(ctx)
      pcall(vim.api.nvim_del_user_command, cmd_name)
      M.load(entry.name)
      local bang = ctx.bang and "!" or ""
      local range = ctx.range > 0 and (ctx.line1 .. "," .. ctx.line2) or ""
      local args = ctx.args ~= "" and (" " .. ctx.args) or ""
      vim.cmd(range .. cmd_name .. bang .. args)
    end, { nargs = "*", bang = true, range = true, complete = "file" })
  end

  for _, km in ipairs(entry.keys) do
    local lhs = type(km) == "string" and km or km[1]
    local rhs = type(km) == "table" and km[2] or nil
    local modes = (type(km) == "table" and km.mode) or "n"
    local desc = type(km) == "table" and km.desc or nil
    vim.keymap.set(modes, lhs, function()
      if rhs == nil then
        pcall(vim.keymap.del, modes, lhs)
      end
      M.load(entry.name)
      if type(rhs) == "function" then
        rhs()
      elseif type(rhs) == "string" then
        local keys = vim.api.nvim_replace_termcodes(rhs, true, false, true)
        vim.api.nvim_feedkeys(keys, "m", false)
      else
        local keys = vim.api.nvim_replace_termcodes(lhs, true, false, true)
        vim.api.nvim_feedkeys(keys, "m", false)
      end
    end, { silent = true, desc = desc })
  end

  if entry.defer then
    vim.api.nvim_create_autocmd("UIEnter", {
      group = aug,
      once = true,
      callback = function()
        vim.schedule(function()
          M.load(entry.name)
        end)
      end,
    })
  end
end

function M.setup(modules)
  if vim.fn.has("nvim-0.12") == 0 then
    vim.notify("vim.pack requires Neovim >= 0.12", vim.log.levels.WARN)
    return
  end

  for _, mod in ipairs(modules) do
    local list = require(mod)
    for _, spec in ipairs(list) do
      register(spec)
    end
  end

  -- Register PackChanged build hooks before calling vim.pack.add
  vim.api.nvim_create_autocmd("PackChanged", {
    group = vim.api.nvim_create_augroup("pack_build_hooks", { clear = true }),
    callback = function(ev)
      local kind = ev.data.kind
      local name = ev.data.spec and ev.data.spec.name
      if (kind == "install" or kind == "update") and name and entries[name] and entries[name].build then
        entries[name].build(ev.data.path)
      end
    end,
  })

  local pack_specs = {}
  for _, name in ipairs(order) do
    local e = entries[name]
    pack_specs[#pack_specs + 1] = {
      src = e.src,
      name = e.name,
      version = e.version,
    }
  end

  -- Intercept default packadd so lazy plugins remain unloaded at startup
  vim.pack.add(pack_specs, {
    confirm = false,
    load = function(plug_data)
      local e = entries[plug_data.spec.name]
      if e then
        e.path = plug_data.path
      end
    end,
  })

  for _, name in ipairs(order) do
    local e = entries[name]
    if e.init then
      e.init()
    end
  end

  local eager = {}
  for _, name in ipairs(order) do
    local e = entries[name]
    if not e.lazy then
      eager[#eager + 1] = e
    else
      setup_triggers(e)
    end
  end

  table.sort(eager, function(a, b)
    return a.priority > b.priority
  end)

  for _, e in ipairs(eager) do
    M.load(e.name)
  end
end

return M
