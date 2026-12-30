-- vrfw: order = 255
-- VRFW's scripts of Match Rules: `order` keeps the framework's one dispatch order over all its script folders (the former
-- Framework/Scripts name order, docs/internal/scripts.md).
-- Fourth tactic slot (docs/framework/fourth-tactic.md): the match's special tactic slot 3, kept by the game for the
-- random super tactic, plays a fourth special tactic instead. Features/MatchRules/Code/fourth_tactic.toml holds the native
-- pieces; this script decides, at each match request, whether the match plays four special tactics: a mod asks for it
-- (`[defaults.fourth_tactic] when_option = "<its row>"` with that row on), in every mode, online included (in a native
-- online room a guest plays with the host's row through the host settings overlay). Off, every native piece answers as
-- the game (slot count 3, the game's button tables, slot 3 of the match teams emptied).

-- VRFW.fourth_tactic is the library (Framework/Lib/fourth_tactic.lua: the rule every script reads); this script adds
-- the match switches and the answer of CMND_VRFW_FOURTH_TACTIC to it.

local info, warn = VRFW.logger("fourth_tactic")

local STATE_ON, STATE_PARTY = "VRFW.fourth_tactic.on", "VRFW.fourth_tactic.party"
local PARTY_GLOBAL = "fourth_tactic_party"
local CELL_NAME, CALL_NAME = "VRFW.FourthTactic", "VRFW.FourthTactic.Call"
-- The engine's special tactic slots per team (TeamInfo +0x2A8, the match team record +0xF00) and the game's count.
local ENGINE_SLOTS, RETAIL_SLOTS = 4, 3
-- A button table entry: 16 bytes, the slot byte at +8 (Match.SpecialTacticsButtons in the game profile).
local ENTRY_SIZE, ENTRY_SLOT = 16, 8
-- The cell: +0 u32 slot count, +8 the special button table, +0x10 the direct one, then the two tables.
local CELL = { COUNT = 0, SPECIAL = 8, DIRECT = 0x10, TABLES = 0x18 }
local CELL_SIZE = CELL.TABLES + 2 * ENGINE_SLOTS * ENTRY_SIZE

-- The stubs of fourth_tactic.toml and the cell field each reads (the u64 immediate at byte 3 of every stub).
local PATCHES = {
  { name = "VRFW.FourthTactic.Buttons", field = CELL.SPECIAL },
  { name = "VRFW.FourthTactic.DirectButtons", field = CELL.DIRECT },
  { name = "VRFW.FourthTactic.HudPlates", field = CELL.COUNT },
  { name = "VRFW.FourthTactic.ModeCheck", field = CELL.COUNT },
  { name = "VRFW.FourthTactic.RecastLoop", field = CELL.COUNT },
  { name = "VRFW.FourthTactic.InputLoop", field = CELL.COUNT },
}
local STUB_IMM_AT = 3

-- The pad layouts: the special tactic buttons and the super tactic button whose entry becomes slot 3.
local LAYOUTS = {
  { special = "FourthTactic.SpecialButtons", super = "FourthTactic.SuperButtons", field = CELL.SPECIAL },
  { special = "FourthTactic.SpecialDirectButtons", super = "FourthTactic.SuperDirectButtons", field = CELL.DIRECT },
}

local cell = nil          -- the cell's address once the native pieces are in place
local failed = false      -- the native pieces could not be put in place (logged once)
local plays = false       -- the match requested last plays four special tactics
local logged = false      -- the first decision is logged even when it is the game's rule

-- A game button getter's table: its address and entry count (the call runs the game's lazy init of the crcs).
local function game_table(fn, scratch)
  VRFW.memory.write("u64", scratch, 0)
  VRFW.memory.write("u32", scratch + 8, 0)
  local ok, why = pcall(VRFW.call, fn, 0, scratch, scratch + 8)
  if not ok then
    return nil, fn .. ": " .. tostring(why)
  end
  local at, count = VRFW.memory.read("u64", scratch), VRFW.memory.read("u32", scratch + 8)
  if type(at) ~= "number" or at == 0 or type(count) ~= "number" or count < 1 then
    return nil, fn .. " answered no table"
  end
  return at, count
end

-- One four-entry table in the cell: the game's special entries of slots 0..2, then its super entry on slot 3.
local function build_table(layout, scratch, table_at)
  local special, count = game_table(layout.special, scratch)
  if special == nil then
    return nil, count
  end
  if count ~= RETAIL_SLOTS then
    return nil, string.format("%s has %d entries, %d expected", layout.special, count, RETAIL_SLOTS)
  end
  local super, why = game_table(layout.super, scratch)
  if super == nil then
    return nil, why
  end
  local bytes = VRFW.memory.read_bytes(special, RETAIL_SLOTS * ENTRY_SIZE)
  local extra = VRFW.memory.read_bytes(super, ENTRY_SIZE)
  if bytes == nil or extra == nil then
    return nil, layout.special .. ": tables not readable"
  end
  extra = extra:sub(1, ENTRY_SLOT) .. string.char(RETAIL_SLOTS) .. extra:sub(ENTRY_SLOT + 2)
  VRFW.memory.write_bytes(table_at, bytes .. extra)
  return table_at
end

-- The cell, the two tables and the six stubs, once per session.
local function install()
  if cell ~= nil or failed then
    return cell ~= nil
  end
  failed = true
  local at = VRFW.memory.buffer(CELL_NAME, CELL_SIZE)
  local scratch = VRFW.memory.buffer(CALL_NAME, 16)
  if at == nil or scratch == nil then
    warn("no memory for the fourth tactic: every match plays the game's three special tactics")
    return false
  end
  VRFW.memory.write("u32", at + CELL.COUNT, RETAIL_SLOTS)
  VRFW.memory.write("u64", at + CELL.SPECIAL, 0)
  VRFW.memory.write("u64", at + CELL.DIRECT, 0)
  for i, layout in ipairs(LAYOUTS) do
    local built, why = build_table(layout, scratch, at + CELL.TABLES + (i - 1) * ENGINE_SLOTS * ENTRY_SIZE)
    if built == nil then
      warn("fourth tactic button table not built (" .. tostring(why) .. "): every match plays the game's three special tactics")
      return false
    end
    layout.built = built
  end
  local requests = {}
  for i, p in ipairs(PATCHES) do
    requests[i] = { p.name, { imm = { { at = STUB_IMM_AT, width = "u64", value = at + p.field } } } }
  end
  local ok, written = pcall(VRFW.patch.apply_all, requests)
  if not (ok and written) then
    warn(string.format("native pieces not written (%s): every match plays the game's three special tactics", tostring(written)))
    return false
  end
  failed = false
  cell = at
  info(string.format("fourth tactic slot ready: %d stub(s), button tables at 0x%X", #PATCHES, at + CELL.TABLES))
  return true
end

-- The party block for the TeamInfo answer of fourth_tactic.toml (it may move between game sessions).
local function publish_party()
  local party = VRFW.game.global(PARTY_GLOBAL)
  pcall(VRFW.state.set, STATE_PARTY, type(party) == "number" and party or 0)
end

-- Whether a match now plays four special tactics, and why not.
local function decide()
  local mods = VRFW.fourth_tactic.asking_mods()
  if #mods == 0 then
    return false, "no mod asks for it"
  end
  if not install() then
    return false, "its native pieces are not in place"
  end
  return true, table.concat(mods, ", ")
end

-- Every native switch to `on` (four special tactics, no super tactics) or off (the game's rule).
local function set_switches(on)
  plays = on
  pcall(VRFW.state.set, STATE_ON, on and 1 or 0)
  if cell == nil then
    return
  end
  VRFW.memory.write("u32", cell + CELL.COUNT, on and ENGINE_SLOTS or RETAIL_SLOTS)
  for _, layout in ipairs(LAYOUTS) do
    VRFW.memory.write("u64", cell + layout.field, on and layout.built or 0)
  end
end

local function refresh(reason)
  publish_party()
  local on, why = decide()
  if on ~= plays or not logged then
    logged = true
    info(string.format("%s: %s special tactics per team (%s)", reason, on and ENGINE_SLOTS or RETAIL_SLOTS, why))
  end
  set_switches(on)
end

--- Advanced: The answer of CMND_VRFW_FOURTH_TACTIC: plays (the match requested last plays four special tactics),
--- usable (VRFW.fourth_tactic.usable: the dock edits the fourth row).
function VRFW.fourth_tactic.state()
  local usable = VRFW.fourth_tactic.usable()
  return plays, usable
end

-- Always on: without a mod asking, the switches stay off and slot 3 of the match teams is emptied (a tactic the save
-- keeps there from an earlier session with the option on never plays).
VRFW.on("save:loaded", function() refresh("save loaded") return nil end)
VRFW.on("match:start_request", function() refresh("match requested") return nil end)
-- A native online room plays a guest with the host's option rows: the decision is taken again when they come and go.
VRFW.on("option:changed", function() refresh("option changed") return nil end)
