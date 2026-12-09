-- The game memory the special move levels read and write: saved players' skill lists and boards, match units' move slots.

local Grades = require("hissatsu_levels/grades")

local Memory = VRFW.memory
local read, write = Memory.read, Memory.write
local u32 = VRFW.ids.unsigned
local band, rshift = bit32.band, bit32.rshift

local M = {}

local F, missing = VRFW.game.fields({
  handle = "CharaData.Handle", card = "CharaData.Card", list = "CharaData.TechniqueList", placed = "CharaData.PlacedSkills", native = "CharaData.NativeSkills",
  list_slots = "Chara.SkillListSlots", list_stride = "SkillListEntry", board_slots = "Chara.BoardSlots",
  entry_skill = "SkillListEntry.Skill", entry_rank = "SkillListEntry.Rank", entry_flag = "SkillListEntry.Flag",
  view_entries = "SkillListView.Entries", view_count = "SkillListView.Count", object_record = "CharaObject.Record",
  unit_skills = "MatchUnit.S0", unit_chara = "MatchUnit.Chara", unit_handle = "Match.UnitHandle",
  unit_stride = "Match.UnitStride", unit_pool = "Match.UnitPoolSize", unit_slots = "Match.UnitSkillSlots",
  unit_slot_stride = "MatchUnitSkill", slot_rank = "MatchUnitSkill.Rank", slot_recast = "MatchUnitSkill.Recast",
  info_recast = "SkillInfo.Recast", user_team = "MatchInfo.UserTeam",
})
--- The game profile name this module misses, nil when every one resolves.
M.missing = F == nil and (missing or "?") or nil

-- a handle's kind: bits 12..15
local KIND_SHIFT, KIND_MASK = 12, 0xF
-- characters: kinds below 0xD except 6 (the game's handle kinds)
local CHARA_KIND_END, NOT_A_CHARA_KIND = 0xD, 6
local SKILL_TABLE = "VictoryRoadDeluxe.skill_table"
local MATCH_INFO = "VictoryRoadDeluxe.match_info"
local INFO_BUFFER, ID_BUFFER, BUFFER_BYTES = "VictoryRoadDeluxe.info", "VictoryRoadDeluxe.id", 8
-- a board slot holds one u32 inventory handle
local HANDLE_BYTES = 4

--- The kind of handle `h`.
function M.kind(h) return band(rshift(h, KIND_SHIFT), KIND_MASK) end

--- Whether `h` is a saved player (VRFW.character.owner answers a saved player himself).
function M.is_saved(h) return h ~= 0 and M.owner(h) == h end

--- Whether `h` is a character handle of any kind.
function M.is_chara(h)
  local k = M.kind(h)
  return h ~= 0 and k < CHARA_KIND_END and k ~= NOT_A_CHARA_KIND
end

--- Whether `a` is a readable address.
-- (the framework's pointer check: a user-space address, so a freed object's stale field such as 0xFFFFFF1000000000 is no
-- record: owner log 2026-11-26 01:46, five bad reads in the save apply's rebuilt lists after a title return)
function M.is_address(a) return type(a) == "number" and VRFW.memory.is_pointer(a) end

--- Whether move `s` has grades (aura and spirit moves have none).
function M.has_grades(s)
  return s ~= 0 and VRFW.auras.type(s) == nil and not VRFW.auras.is_spirit_move(s)
end

--- Whether move `s` can gain grades: it has grades and its kind's technique look does not keep it at +0 (VRFW.TechniqueLook
--- `levelable = false`, e.g. the Talents).
function M.levelable(s)
  return M.has_grades(s) and VRFW.technique_looks.levelable(s)
end

--- The grade move `s` takes when grade `g` is asked: `g`, or 0 for a move that never gains a grade.
function M.grade_for(s, g)
  if M.levelable(s) then return g end
  return 0
end

--- The saved record of character `h` ({ addr, param, ... }), nil when unknown.
function M.record(h)
  local ok, r = pcall(VRFW.character.record, h)
  if ok and type(r) == "table" then return r end
  return nil
end

--- The saved player that owns character `h`, nil when none.
function M.owner(h)
  if h == 0 then return nil end
  local ok, o = pcall(VRFW.character.owner, h)
  if ok and type(o) == "number" and o ~= 0 then return o end
  return nil
end

--- The saved player whose levels character `h` plays: himself when saved, else his owner or the owner of his match
--- copy; nil for a character of nobody (a rival, an NPC). The one owner rule of counting, lists and installs.
function M.saved_owner(h)
  if not h or h == 0 then return nil end
  if M.is_saved(h) then return h end
  local o = M.owner(h)
  if o then return o end
  local ok, c = pcall(VRFW.character.copy_owner, h)
  if ok and type(c) == "number" and c ~= 0 then return c end
  return nil
end

--- The address of skill_list entry `i` of the record at `addr`.
function M.list_entry(addr, i) return addr + F.list + i * F.list_stride end

--- The saved record of a character object (the chara:moves and list build argument), nil when unreadable.
function M.object_record(obj)
  if not M.is_address(obj) then return nil end
  local rec = read("ptr", obj + F.object_record)
  return M.is_address(rec) and rec or nil
end

--- The handle and card at the head of the record at `rec`.
function M.record_head(rec)
  return u32(read("u32", rec + F.handle) or 0), u32(read("u32", rec + F.card) or 0)
end

--- Every skill_list entry of the record at `addr`: { { at, skill, rank } }.
function M.list_entries(addr)
  local out = {}
  for i = 0, F.list_slots - 1 do
    local at = M.list_entry(addr, i)
    out[#out + 1] = { at = at, skill = u32(read("u32", at + F.entry_skill) or 0), rank = read("u8", at + F.entry_rank) or 0 }
  end
  return out
end

--- The entries of a list the game is building: { { at, skill, rank, flag } } (at most `limit`).
function M.view_entries(view, limit)
  local entries = read("ptr", view + F.view_entries)
  local count = math.min(read("u64", view + F.view_count) or 0, limit)
  local out = {}
  if not M.is_address(entries) then return out end
  for i = 0, count - 1 do
    local at = entries + i * F.list_stride
    out[#out + 1] = { at = at, skill = u32(read("u32", at + F.entry_skill) or 0), rank = read("u8", at + F.entry_rank) or 0,
      flag = read("u8", at + F.entry_flag) or 0 }
  end
  return out
end

--- Writes the grade byte of a list entry; true when written.
function M.write_entry_rank(at, rank) return write("u8", at + F.entry_rank, rank) == true end

--- Sets the saved rank of move `skill` of character `hdl` to `pick(current)` when that answers a rank; answers entry, old, new.
function M.write_saved_rank(hdl, skill, pick)
  local r = M.record(hdl)
  if not r or not M.is_address(r.addr) then return nil end
  for i, e in ipairs(M.list_entries(r.addr)) do
    if e.skill == skill then
      local n = pick(e.rank)
      if n ~= nil and n ~= e.rank and M.write_entry_rank(e.at, n) then return i - 1, e.rank, n end
      return i - 1, e.rank, e.rank
    end
  end
  return nil
end

--- The saved character a match unit plays.
function M.unit_chara(unit) return u32(read("u32", unit + F.unit_chara) or 0) end

--- The address of move slot `slot` of match unit `unit`.
function M.unit_slot_at(unit, slot) return unit + F.unit_skills + slot * F.unit_slot_stride end

--- The slot of move `skill` in match unit `unit`, nil when it has none.
function M.unit_slot(unit, skill)
  for i = 0, F.unit_slots - 1 do
    if u32(read("u32", M.unit_slot_at(unit, i)) or 0) == skill then return i end
  end
  return nil
end

--- The move and live rank of slot `slot` of match unit `unit`, nil when the slot is out of range.
function M.unit_move(unit, slot)
  if slot >= F.unit_slots then return nil end
  local at = M.unit_slot_at(unit, slot)
  return u32(read("u32", at) or 0), read("u8", at + F.slot_rank)
end

--- Writes the live rank of slot `slot` of match unit `unit`.
function M.write_unit_rank(unit, slot, rank)
  return write("u8", M.unit_slot_at(unit, slot) + F.slot_rank, rank) == true
end

local info_out, id_buffer = nil, nil

-- the game's skill info entry of move `id` (SkillInfo), nil when the table or the move is missing
local function skill_info(id)
  local table_at = VRFW.game.global(SKILL_TABLE)
  if not id or id == 0 or not table_at then return nil end
  info_out = info_out or Memory.buffer(INFO_BUFFER, BUFFER_BYTES)
  id_buffer = id_buffer or Memory.buffer(ID_BUFFER, BUFFER_BYTES)
  write("ptr", info_out, 0)
  write("u32", id_buffer, id)
  if not pcall(VRFW.call, "Technique.SkillInfoFind", table_at, info_out, id_buffer) then return nil end
  local found = read("ptr", info_out) or 0
  return M.is_address(found) and found or nil
end

--- The base recast of move `move` in seconds (skill_config recastTime, before levels), nil when unknown; 0 = no recast.
function M.base_recast(move)
  local found = skill_info(u32(tonumber(move) or 0))
  return found and read("f32", found + F.info_recast) or nil
end

--- Sets the recast of slot `slot` of match unit `unit` from its move's base recast and live rank: move, rank, old, new.
function M.apply_recast(unit, slot)
  local id, rank = M.unit_move(unit, slot)
  if not rank then return nil end
  local found = skill_info(id)
  if not found then return nil end
  local at = M.unit_slot_at(unit, slot)
  local base, old = read("f32", found + F.info_recast), read("f32", at + F.slot_recast)
  if not base or not old then return nil end
  local new = Grades.recast(base, rank)
  if old ~= new then write("f32", at + F.slot_recast, new) end
  return id, rank, old, new
end

--- Every live match unit that plays saved player `hdl` or a copy of him.
function M.units_of(hdl)
  local units = VRFW.game.global("Match.SoccerUnits")
  local out = {}
  if not units then return out end
  for k = 0, F.unit_pool - 1 do
    local u = units + k * F.unit_stride
    if u32(read("u32", u + F.unit_handle) or 0) ~= 0 then
      local ch = M.unit_chara(u)
      if ch ~= 0 and M.saved_owner(ch) == hdl then out[#out + 1] = { unit = u, chara = ch } end
    end
  end
  return out
end

--- The user's team of the running match, nil when unknown.
function M.user_team()
  local m = VRFW.game.global(MATCH_INFO)
  return m and read("u8", m + F.user_team)
end

--- The inventory handles on the board slots of saved player `hdl` ([slot] = handle, 0 = empty), nil when unreadable.
function M.board_handles(hdl)
  local r = M.record(hdl)
  if not r or not M.is_address(r.addr) then return nil end
  local out = {}
  for s = 0, F.board_slots - 1 do
    local inv = u32(read("u32", r.addr + F.placed + s * HANDLE_BYTES) or 0)
    if inv == 0 then inv = u32(read("u32", r.addr + F.native + s * HANDLE_BYTES) or 0) end
    out[s] = inv
  end
  return out
end

--- The item of inventory handle `inv`, 0 when none.
function M.item_of(inv)
  if inv == 0 then return 0 end
  local ok, item = pcall(VRFW.item.of_inv, inv)
  return ok and u32(item or 0) or 0
end

--- The item ids on the board slots of saved player `hdl` ([slot] = item, 0 = empty), nil when unreadable.
function M.board_items(hdl)
  local handles = M.board_handles(hdl)
  if not handles then return nil end
  local out = {}
  for s = 0, F.board_slots - 1 do out[s] = M.item_of(handles[s]) end
  return out
end

--- The skill_list entry count.
function M.list_slots() return F.list_slots end

--- Where move `skill` is among player `hdl`'s moves: "list", "board", or nil.
function M.where(hdl, skill)
  local r = M.record(hdl)
  if not r or not M.is_address(r.addr) then return nil end
  for _, e in ipairs(M.list_entries(r.addr)) do
    if e.skill == skill then return "list" end
  end
  local items = M.board_items(hdl) or {}
  for s = 0, F.board_slots - 1 do
    if items[s] == skill then return "board" end
  end
  return nil
end

--- The saved player whose level move `skill` of saved player `own` has: `own`, or the partner of his miximax when the
--- fusion passes him that move and his own list and board do not hold it (owner 2026-12-09: an inherited move keeps
--- the partner's level, in the menus and in the match; its uses count for the partner). `own` itself when unknown.
function M.level_owner(own, skill)
  if not own or own == 0 or skill == 0 or M.where(own, skill) then return own end
  local mx = VictoryRoadDeluxe.Miximax
  if type(mx) ~= "table" or type(mx.MoveLender) ~= "function" then return own end
  local ok, partner = pcall(mx.MoveLender, own, skill)
  partner = ok and u32(tonumber(partner) or 0) or 0
  if partner == 0 then return own end
  return M.saved_owner(partner) or own
end

return M
