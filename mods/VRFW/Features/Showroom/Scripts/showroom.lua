-- vrfw: order = 850
-- VRFW's scripts of Interface Showroom: `order` keeps the framework's one dispatch order over all its script folders (the former
-- Framework/Scripts name order, docs/internal/scripts.md).
-- Showrooms, script side (docs/framework/showroom.md §4): the declaration a showroom screen (vrfw_showroom_menu) draws
-- with, its layout (VRFW's options.toml [config.showroom.layout] with the declaration's `layout` laid on it) and its
-- places packed for CMND_VRFW_SHOWROOM_LOAD, plus the filter and sort the player left it on in this session.
--- Internal: The showroom service of the script VM, answered by CMND_VRFW_SHOWROOM_DECL and CMND_VRFW_SHOWROOM_REMEMBER.
VRFW.showrooms = VRFW.showrooms or {}

local Showroom = require "lib/showroom"
local info, warn = VRFW.logger("showroom")

-- The declaration type, and the section of VRFW's options.toml with the screen's settings and generic layout.
local TYPE, NAME = "VRFW.Menu.Showroom", "showroom"
local UNSIGNED = 4294967296     -- a crc32 sent through a menu parameter may come back as a signed 32-bit number

local declared = nil            -- crc32(key) -> the checked declaration record and its key, read once
local remembered = {}           -- key -> { filter, sort }: what the screen was left on in this session

-- Every showroom of the active mods by the crc32 of its key (`<mod>.<id>`); a later mod in load order wins a key.
local function showrooms()
  if declared ~= nil then return declared end
  declared = {}
  local schema, why = VRFW.declarations.schema(TYPE)
  if not schema then
    warn("no showroom: " .. tostring(why))
    return declared
  end
  for _, d in ipairs(VRFW.declarations.load(schema, warn)) do
    if type(d.key) == "string" then
      declared[VRFW.crc32(d.key)] = { key = d.key, record = d.v, where = d.where }
    end
  end
  return declared
end

--- Internal: CMND_VRFW_SHOWROOM_DECL(key) -> the showroom whose key's crc32 is `key`, as its screen draws it: the
--- declaration's fields, `key`, `places` (its places packed for CMND_VRFW_SHOWROOM_LOAD), `layout` (VRFW's
--- [config.showroom.layout] with the declaration's `layout` laid on it), `screen` (the rest of [config.showroom]: the
--- menu, the pools, the sounds) and `remembered` ({ filter, sort } of this session, nil before the first visit); nil when
--- no active mod declares it.
function VRFW.showrooms.declaration(key)
  local n = tonumber(key) or 0
  if n < 0 then n = n + UNSIGNED end
  local d = showrooms()[n]
  if d == nil then
    warn(string.format("no showroom declares the key crc %08X", n))
    return nil
  end
  local section = VRFW.config(NAME, {})
  section = type(section) == "table" and section or {}
  local out = VRFW.lists.deep_copy(d.record)
  out.key = d.key
  out.places = Showroom.pack_places(d.record.place or {})
  out.layout = VRFW.lists.deep_merge(section.layout, d.record.layout)
  out.screen = {}
  for k, v in pairs(section) do
    if k ~= "layout" then out.screen[k] = v end
  end
  out.remembered = remembered[d.key]
  info(string.format("declaration %s (%s), %d place(s)", d.key, tostring(d.where), #(d.record.place or {})))
  return out
end

--- Internal: CMND_VRFW_SHOWROOM_REMEMBER(key, filter, sort) -> true: showroom `key` (`<mod>.<id>`) opens on this filter
--- and sort the next time in this session.
function VRFW.showrooms.remember(key, filter, sort)
  remembered[tostring(key)] = { filter = tostring(filter), sort = tostring(sort) }
  return true
end
