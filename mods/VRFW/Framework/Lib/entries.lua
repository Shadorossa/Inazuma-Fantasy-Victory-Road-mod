-- Advanced: Read once; a mod reload re-runs the scripts.

local M = {}

local _, warn = VRFW.logger("game_entries")

local Id = VRFW.ids
local function u32(v) return Id.unsigned_or(v, nil) end

local PROFILE = nil      -- name -> { rva, offset, kind = "function" | "site" }
local LABEL = nil

-- The reference profile (the build.toml with no `inherits`) from the framework's own game/ folder.
local function read_profile()
  if PROFILE then return PROFILE end
  PROFILE = {}
  local ok, list = pcall(VRFW.files.declarations, "game")
  if not ok or type(list) ~= "table" then return PROFILE end
  local builds = {}      -- label -> { base = <file name> -> data }
  for _, f in ipairs(list) do
    if f.mod == "VRFW" and type(f.file) == "string" and type(f.data) == "table" then
      local label, base = f.file:match("([^/\\]+)[/\\]([^/\\]+)%.toml$")
      if label and label:sub(1, 1) ~= "_" then
        builds[label] = builds[label] or {}
        builds[label][base] = f.data
      end
    end
  end
  for label, parts in pairs(builds) do
    local b = parts.build
    if type(b) == "table" and b.inherits == nil and (LABEL == nil or label < LABEL) then LABEL = label end
  end
  if not LABEL then return PROFILE end
  for _, part in ipairs({ { "functions", "function" }, { "sites", "site" } }) do
    local t = builds[LABEL][part[1]]
    for _, e in ipairs(type(t) == "table" and type(t[part[2]]) == "table" and t[part[2]] or {}) do
      if type(e.name) == "string" and not PROFILE[e.name] then
        PROFILE[e.name] = { rva = u32(e.rva), offset = tonumber(e.offset) or 0, kind = part[2] }
      end
    end
  end
  return PROFILE
end

--- Internal: The label of the game build the entry table describes.
function M.reference()
  read_profile()
  return LABEL
end

-- the type of the files that declare game functions and hooks ([[VRFW.Function]], [[VRFW.Hook]])
local CODE_TYPE = "VRFW.Game.Code"
local FILES = nil

local function files()
  if FILES then return FILES end
  FILES = {}
  local ok, list = pcall(VRFW.files.declarations, CODE_TYPE)
  if not ok or type(list) ~= "table" then
    warn(CODE_TYPE .. " declarations not readable: " .. tostring(list))
    return FILES
  end
  FILES = list
  return FILES
end

local function matches(entry, name, d)
  if d.game == name then return true end
  if d.game ~= nil or not entry then return false end
  -- an inline signature (the VRFW.Game.Code type, schema 1): the profile entry's address
  local rva = u32(d.rva)
  return rva ~= nil and entry.rva ~= nil and rva + (tonumber(d.offset) or 0) == entry.rva + entry.offset
end

--- Internal: The mods declaring hook `name`, as an array.
function M.declarers(name)
  local entry = read_profile()[name]
  local out = {}
  for _, f in ipairs(files()) do
    local v = type(f.data) == "table" and type(f.data.VRFW) == "table" and f.data.VRFW or {}
    for _, kind in ipairs({ { "Function", "function" }, { "Hook", "hook" } }) do
      for _, d in ipairs(type(v[kind[1]]) == "table" and v[kind[1]] or {}) do
        if type(d) == "table" and matches(entry, name, d) then
          out[#out + 1] = { mod = f.mod, file = f.file, kind = kind[2], name = tostring(d.name), decl = d }
        end
      end
    end
  end
  return out
end

--- Internal: The subscribers `subs` in the order they run.
function M.run_order(subs)
  local out = {}
  for i = #subs, 1, -1 do
    if subs[i].kind == "hook" then out[#out + 1] = subs[i] end
  end
  local pos = {}
  for i, s in ipairs(out) do pos[s] = i end
  local function ord(s) return tonumber(type(s.decl) == "table" and s.decl.order or 0) or 0 end
  table.sort(out, function(a, b)
    if ord(a) ~= ord(b) then return ord(a) > ord(b) end
    return pos[a] < pos[b]
  end)
  return out
end

--- Advanced: The values declaration `decl` answers for argument `arg`, as an array.
function M.answered_values(decl, arg)
  local want = "args[" .. tostring(arg or 1) .. "]"
  local seen, out = {}, {}
  local function cond(c)
    if type(c) == "table" and c.value == want and tonumber(c.equals) then
      local n = tonumber(c.equals)
      if not seen[n] then
        seen[n] = true
        out[#out + 1] = n
      end
    end
  end
  for _, a in ipairs(type(decl.answer) == "table" and decl.answer or {}) do
    local w = a.when
    if type(w) == "table" and w.value ~= nil then
      cond(w)
    elseif type(w) == "table" then
      for _, c in ipairs(w) do cond(c) end
    end
  end
  table.sort(out)
  return out
end

local MANIFESTS = nil

--- Internal: The mods exporting `name`, as an array.
function M.exporters(name)
  if not MANIFESTS then
    local ok, list = pcall(VRFW.files.declarations, "mod.toml")
    MANIFESTS = ok and type(list) == "table" and list or {}
  end
  local out = {}
  for i = #MANIFESTS, 1, -1 do
    local f = MANIFESTS[i]
    local ex = type(f.data) == "table" and f.data.exports or nil
    for _, t in ipairs(type(ex) == "table" and type(ex.tables) == "table" and ex.tables or {}) do
      if t == name then
        out[#out + 1] = f.mod
        break
      end
    end
  end
  return out
end

--- Internal: The first key part of every row of mod `mod`'s [[VRFW.Table]] `name` (sorted, unique; {} = rows filled by scripts only).
function M.table_keys(mod, name)
  local seen, out = {}, {}
  for _, f in ipairs(files()) do
    local v = f.mod == mod and type(f.data) == "table" and type(f.data.VRFW) == "table" and f.data.VRFW or {}
    for _, t in ipairs(type(v.Table) == "table" and v.Table or {}) do
      if type(t) == "table" and t.name == name then
        for _, r in ipairs(type(t.rows) == "table" and t.rows or {}) do
          local k = type(r) == "table" and type(r.key) == "table" and tonumber(r.key[1]) or nil
          if k and not seen[k] then
            seen[k] = true
            out[#out + 1] = k
          end
        end
      end
    end
  end
  table.sort(out)
  return out
end

--- Internal: "mod.name" of a declaration.
function M.label(s)
  return tostring(s.mod) .. "." .. tostring(s.name)
end

--- Internal: One line: the hooks in run order (" > "), then the callers ("called by …"), for the boot log.
function M.describe(name, subs)
  local chain, callers, seen = {}, {}, {}
  for _, s in ipairs(M.run_order(subs)) do chain[#chain + 1] = M.label(s) end
  for _, s in ipairs(subs) do
    if s.kind == "function" and not seen[s.mod] then
      seen[s.mod] = true
      callers[#callers + 1] = tostring(s.mod)
    end
  end
  local hooks = #chain > 0 and (table.concat(chain, " > ") .. " > game") or "not hooked"
  local calls = #callers > 0 and ("; called by " .. table.concat(callers, ", ")) or ""
  return string.format("%s: %s%s", name, hooks, calls)
end

return M
