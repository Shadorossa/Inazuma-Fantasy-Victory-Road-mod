-- Game mode folders: each game mode of a mod keeps its own files in modloader_saves\global\<mod>\Modes\<Mode>\, apart
-- from the save slots and from the other modes (docs/framework/save-slots.md «Game mode folders»).
--- Library: a game mode's own save folder: documents, values, schema and «delete this mode's data».

local Mode = {}

-- the folder's header: its schema and the mode's values ({ "schema": N, "values": { ... } })
local HEADER = "mode.json"
local SCOPE_PREFIX = "mode:"

local Folder = {}
Folder.__index = Folder

local folders = {}

--- VRFW.save.mode.is_scope(scope): true when `scope` names a game mode's folder (`"mode:<Mode>"`).
function Mode.is_scope(scope)
  return type(scope) == "string" and scope:sub(1, #SCOPE_PREFIX) == SCOPE_PREFIX
end

--- VRFW.save.mode.open(name): the save folder of the calling mod's game mode `name` (`global\<mod>\Modes\<name>\`); the same folder object for the same name. Call: at load or in a handler.
function Mode.open(name)
  local folder = folders[name]
  if folder == nil then
    folder = setmetatable({ name = name, scope = SCOPE_PREFIX .. name, header = nil, refused = nil }, Folder)
    folders[name] = folder
  end
  return folder
end

--- The header of the folder, read once: { schema = N or nil, values = {} }; and why when it could not be read (then it is
--- not kept, and nothing writes over the file).
function Folder:read_header()
  if self.header ~= nil then return self.header end
  local text, why = VRFW.save.doc.read_text(HEADER, self.scope)
  local header = { values = {} }
  if text == nil and why ~= nil then
    VRFW.warn(string.format("mode %s: %s not read: %s", self.name, HEADER, tostring(why)))
    return header, why
  end
  if text ~= nil and text ~= "" then
    local ok, j = pcall(VRFW.json.decode, text)
    if not (ok and type(j) == "table") then
      local _, kept = VRFW.save.doc.set_aside(HEADER, self.scope)
      VRFW.error(string.format("mode %s: %s unreadable (%s); set aside: %s", self.name, HEADER, tostring(j), tostring(kept)))
    else
      header.schema = tonumber(j.schema)
      if type(j.values) == "table" then header.values = j.values end
    end
  end
  self.header = header
  return header
end

--- Writes the header; answers true, or false and why.
function Folder:write_header()
  local h = self:read_header()
  local fields = { { "schema", h.schema } }
  if next(h.values) ~= nil then fields[#fields + 1] = { "values", h.values } end
  return VRFW.save.doc.write_text(HEADER, VRFW.json.encode(VRFW.json.object(fields), true), self.scope)
end

--- folder:schema(): the schema the folder's files are in (nil = a folder that never had one).
function Folder:schema()
  return self:read_header().schema
end

--- folder:upgrade(want[, steps]): brings the folder to schema `want`: a folder without a schema takes `want`; an older one keeps a copy of its header (`mode.v<N>.json`) and runs steps[N](folder) for each schema N up to `want` (each step answers true, or false and why); a newer one (a later build wrote it) is kept as it is and every write of this folder is refused for the session. Answers true, or false and why. Call: in a handler (not while the script loads).
function Folder:upgrade(want, steps)
  local h, unread = self:read_header()
  if unread then return false, unread end
  if h.schema == nil then
    h.schema = want
    return self:write_header()
  end
  if h.schema > want then
    self.refused = string.format("its files are in schema %d, newer than this build's %d: kept as they are", h.schema, want)
    VRFW.warn(string.format("mode %s: %s", self.name, self.refused))
    return false, self.refused
  end
  if h.schema == want then return true end
  local kept, where = VRFW.save.doc.keep_old(HEADER, h.schema, self.scope)
  if not kept then return false, "the old header could not be kept: " .. tostring(where) end
  for from = h.schema, want - 1 do
    local step = steps and steps[from]
    if step then
      local ok, done, why = pcall(step, self)
      if not (ok and done) then
        self.refused = string.format("schema %d -> %d failed: %s", from, from + 1, tostring(ok and why or done))
        VRFW.error(string.format("mode %s: %s", self.name, self.refused))
        return false, self.refused
      end
    end
    h.schema = from + 1
    local wrote, why = self:write_header()
    if not wrote then return false, why end
  end
  VRFW.log(string.format("mode %s: its folder is in schema %d", self.name, want))
  return true
end

--- folder:get(key[, default]): the mode's value `key` (kept in the folder's header). Call: in a handler (not while the script loads).
function Folder:get(key, default)
  local v = self:read_header().values[key]
  if v == nil then return default end
  return v
end

--- folder:set(key, value): keeps the mode's value `key` (nil removes it), written at once. Answers true, or false and why. Call: in a handler (not while the script loads).
function Folder:set(key, value)
  if self.refused then return false, self.refused end
  local h, unread = self:read_header()
  if unread then return false, unread end
  h.values[key] = value
  return self:write_header()
end

--- folder:read_text(file): the text of the mode's file `file` (nil when none), or nil and the error. Call: in a handler (not while the script loads).
function Folder:read_text(file)
  return VRFW.save.doc.read_text(file, self.scope)
end

--- folder:print(file): the fingerprint { size, crc } of the mode's file `file` (nil when none). Call: in a handler (not while the script loads).
function Folder:print(file)
  return VRFW.save.doc.print(file, self.scope)
end

--- folder:write_text(file, text): keeps `text` as the mode's file `file`. Answers true and where, or false and why. Call: in a handler (not while the script loads).
function Folder:write_text(file, text)
  if self.refused then return false, self.refused end
  return VRFW.save.doc.write_text(file, text, self.scope)
end

--- folder:set_aside(file): takes the mode's file `file` and its backups out of use (into the folder's `.archive\`). Call: in a handler (not while the script loads).
function Folder:set_aside(file)
  return VRFW.save.doc.set_aside(file, self.scope)
end

--- folder:doc(file, opts): a document store (VRFW.save.doc.new) for the mode's file `file`; its writes are refused while the folder is (a folder of a later build). Call: at load or in a handler.
function Folder:doc(file, opts)
  opts = opts or {}
  opts.scope = self.scope
  opts.refuse = function() return self.refused end
  return VRFW.save.doc.new(file, opts)
end

--- folder:remove(): «delete this mode's data»: the whole folder goes to the mod's `global\<mod>\.archive\Modes\` (never deleted); the other modes, the mod's other data and every save slot stay. Answers true and where, or false and why. Call: in a handler (not while the script loads).
function Folder:remove()
  local ok, done, where = pcall(VRFW.save.mode_remove, self.name)
  if not ok then return false, tostring(done) end
  if done then
    self.header, self.refused = nil, nil
    VRFW.save.doc.forget_scope(self.scope)
    VRFW.log(string.format("mode %s: its data taken out of use: %s", self.name, tostring(where)))
  end
  return done == true, where
end

return Mode
