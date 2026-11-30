-- Advanced: The technique families every active mod declares (`[[VRFW.HissatsuFamily]]` of the VRFW.Hissatsu type, in load order) and the families of a move.

local _, warn = VRFW.logger("move_families")

local u32 = VRFW.ids.unsigned

-- the move files, read by their type, and their record that declares families (named by `id`)
local HISSATSU_TYPE, FAMILY_RECORD = "VRFW.Hissatsu", "VRFW.HissatsuFamily"

local M = {}

local FAMILIES = nil   -- the declared families, load order
local OF_MOVE = nil    -- [move id] = the 1-based indices of its families in FAMILIES

-- `<mod>.<Name>` of a family id a mod writes (`<Name>` alone is the declaring mod's own)
local function full_key(id, mod)
  if string.find(id, ".", 1, true) then return id end
  return tostring(mod) .. "." .. id
end

-- one family: its key, its last name segment, its text key, its icon and its move ids (the technique type's index)
local function family(key, d)
  local moves = {}
  for i, id in ipairs(VRFW.technique_family(key) or {}) do moves[i] = u32(id) end
  return { key = key, name = string.match(key, "([^%.]+)$") or key, text = type(d.text) == "string" and d.text or "",
    icon = type(d.icon) == "string" and d.icon or "", moves = moves }
end

local function read()
  local list, at = {}, {}
  for _, f in ipairs(VRFW.files.declarations(HISSATSU_TYPE, FAMILY_RECORD)) do
    local records = type(f.data) == "table" and type(f.data.VRFW) == "table" and f.data.VRFW.HissatsuFamily or nil
    for i, d in ipairs(type(records) == "table" and records or {}) do
      if type(d) ~= "table" or type(d.id) ~= "string" or d.id == "" then
        warn(string.format("mods/%s/%s: [[%s]] #%d has no id: left out", tostring(f.mod), tostring(f.file), FAMILY_RECORD, i))
      else
        local key = full_key(d.id, f.mod)
        -- a later mod that declares the same family replaces it in place
        if at[key] then
          list[at[key]] = family(key, d)
        else
          list[#list + 1] = family(key, d)
          at[key] = #list
        end
      end
    end
  end
  return list
end

--- Advanced: The declared families, load order: { key, name, text, icon, moves = { move id, ... } } each; read once.
function M.list()
  if not FAMILIES then FAMILIES = read() end
  return FAMILIES
end

--- Advanced: The 1-based indices in M.list() of the families that hold move `move` (empty when none).
function M.indices_of(move)
  if not OF_MOVE then
    OF_MOVE = {}
    for i, fam in ipairs(M.list()) do
      for _, m in ipairs(fam.moves) do
        local of = OF_MOVE[m] or {}
        of[#of + 1] = i
        OF_MOVE[m] = of
      end
    end
  end
  return OF_MOVE[u32(move)] or {}
end

--- Advanced: The families that hold move `move`, load order (entries of M.list()).
function M.of_move(move)
  local out = {}
  for _, i in ipairs(M.indices_of(move)) do out[#out + 1] = FAMILIES[i] end
  return out
end

return M
