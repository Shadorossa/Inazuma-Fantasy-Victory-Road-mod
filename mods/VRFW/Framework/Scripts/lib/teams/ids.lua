-- Advanced: Team ids at run time: the team_config id of a mod's new team named `<mod>.<name>` (the [[add]] of a VRFW.Team file).

local M = {}

local NEW_TEAM_PREFIX = "evt_te_"
local NEW_TEAM_DIGITS = 6

local by_key = nil   -- "<mod>.<name>" -> { key = declared game key or nil, name = the [[add]] id, mod = owner, file = its file }
local index_error = nil   -- why the index could not be read, when it could not

local _, warn = VRFW.logger("VRFW.teams.ids")

local crc = VRFW.crc32

local trim = VRFW.strings.trim

-- the type of the team files: each team is an [[add]] named by its `id`
local TEAM_TYPE = "VRFW.Team"
--- Advanced: The declaration type of the team files (each team is an [[add]] named by its `id`).
M.TEAM_TYPE = TEAM_TYPE
--- Advanced: The key suffix of the framework's free-match copy of a team (the team engine's fm_flat_team).
M.FLAT_TEAM_SUFFIX = "_flat"

-- The index reads only these keys of each team: every team's whole record in one script's VM is several times its memory limit.
local INDEX_KEYS = { "add.id", "add.key" }

-- every active mod's team declarations, first declaration of an id kept (as the team build does)
local function load()
  by_key = {}
  local ok, files = pcall(VRFW.files.declarations, TEAM_TYPE, INDEX_KEYS)
  if not ok or type(files) ~= "table" then
    index_error = tostring(files)
    warn(TEAM_TYPE .. ": the team index could not be read (" .. index_error .. "): no <mod>.<name> team resolves")
    return
  end
  for _, f in ipairs(files) do
    local data = type(f.data) == "table" and f.data or {}
    for _, d in ipairs(type(data.add) == "table" and data.add or {}) do
      if type(d) == "table" and type(d.id) == "string" and d.id ~= "" and type(f.mod) == "string" then
        local name = trim(d.id)
        local full = name:find(".", 1, true) and name or (f.mod .. "." .. name)
        if by_key[full] == nil then
          local game_key = type(d.key) == "string" and trim(d.key) or ""
          by_key[full] = { key = game_key ~= "" and game_key or nil, name = name, mod = f.mod, file = f.file }
        end
      end
    end
  end
end

--- Advanced: The [[add]] record of team `<mod>.<name>` as its VRFW.Team file declares it (the first declaration of the
--- id, as the team build keeps it; VRFW.Team has no Lua declaration schema, so VRFW.declarations does not read it);
--- nil, why when no active mod declares it. Only the file that declares it is read, once.
function M.declaration(full)
  if type(full) ~= "string" then return nil, "not a <mod>.<name> reference: " .. tostring(full) end
  if not by_key then load() end
  local d = by_key[trim(full)]
  if not d then
    return nil, index_error and (TEAM_TYPE .. ": the team index could not be read (" .. index_error .. ")")
      or (TEAM_TYPE .. ": no declaration " .. full)
  end
  if d.record == nil then
    local ok, files = pcall(VRFW.files.declarations, d.file)
    if not ok or type(files) ~= "table" then return nil, TEAM_TYPE .. ": " .. d.file .. " not readable (" .. tostring(files) .. ")" end
    for _, f in ipairs(files) do
      if f.mod == d.mod and f.file == d.file and d.record == nil then
        local data = type(f.data) == "table" and f.data or {}
        for _, rec in ipairs(type(data.add) == "table" and data.add or {}) do
          if type(rec) == "table" and type(rec.id) == "string" and trim(rec.id) == d.name then
            d.record = rec
            break
          end
        end
      end
    end
    if d.record == nil then return nil, TEAM_TYPE .. ": " .. full .. " not found again in " .. d.file end
  end
  return d.record
end

--- Advanced: the team id of `<mod>.<name>`; nil when no active mod declares it or its number is not pinned yet
function M.of(full)
  if type(full) ~= "string" then return nil end
  if not by_key then load() end
  local d = by_key[trim(full)]
  if not d then return nil end
  if d.key then return crc(d.key) end
  if not (VRFW.ids and VRFW.ids.resolve) then return nil end
  local ok, n = pcall(VRFW.ids.resolve, "team", trim(full) .. "#team")
  if not ok or type(n) ~= "number" then return nil end
  return crc(NEW_TEAM_PREFIX .. string.format("%0" .. NEW_TEAM_DIGITS .. "d", math.floor(n) % 1000000))
end

return M
