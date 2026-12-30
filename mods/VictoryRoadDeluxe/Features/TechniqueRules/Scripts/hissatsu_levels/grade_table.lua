-- The native table of the stored grades (hissatsu_levels.toml): the skill list build answer gives each saved player's
-- list entry its stored grade without calling the script (the menus build lists 117-236 times a second: 4-9 ms/s of
-- script hooks until 2026-12-11). Grades: (slot, saved player, move) -> grade above +0; Ungraded: the moves without
-- grades (auras, spirit moves); Ready: the slot whose grades are all in the table. While the active slot is not Ready,
-- the script's own build handler runs (Sync.on_build).

local Records = require("hissatsu_levels/records")

local Keys = VRFW.save.card_keys
local Native = VRFW.native
local u32 = VRFW.ids.unsigned

local M = {}

local GRADES = "VictoryRoadDeluxe.HissatsuGrades"
local READY = "VictoryRoadDeluxe.HissatsuGrades.Ready"
local UNGRADED = "VictoryRoadDeluxe.HissatsuGrades.Ungraded"

-- the slot whose grades are in the table, nil while none is
local ready_slot = nil
local ungraded_filled = false
-- the moves the table holds of each player: { [handle] = { [move] = true } }
local held = {}

-- the moves without grades (Records.has_grades false), filled once: the aura and spirit tables do not change in a session
local function fill_ungraded()
  if ungraded_filled then return end
  ungraded_filled = true
  for _, id in ipairs(VRFW.auras.ids() or {}) do
    if VRFW.auras.type(id) ~= nil then Native.table_set(UNGRADED, u32(id), 1) end
  end
  for id in pairs(VRFW.auras.spirit_moves() or {}) do Native.table_set(UNGRADED, u32(id), 1) end
end

--- Fills the table from store `st` (the active slot's, nil on a slot the levels leave alone): every stored grade above
--- +0 by the player's handle now. The slot is Ready only when every card of the store answers a handle (the slot's cards
--- are read); answers true when it is.
function M.fill(st)
  Native.table_clear(READY)
  ready_slot, held = nil, {}
  if not st or st.waiting or not Keys.ready() then
    Native.table_clear(GRADES)
    return false
  end
  fill_ungraded()
  local entries = {}
  for card_id, moves in pairs(st.map) do
    local hdl = u32(Keys.handle(card_id) or 0)
    if hdl ~= 0 and type(moves) == "table" then
      for sk, e in pairs(moves) do
        local s = tonumber(sk, 16)
        local g = s and type(e) == "table" and Records.grade_for(s, tonumber(e[2]) or 0) or 0
        if g > 0 then
          entries[#entries + 1] = { { st.slot, hdl, s }, g }
          held[hdl] = held[hdl] or {}
          held[hdl][s] = true
        end
      end
    end
  end
  Native.table_replace(GRADES, nil, entries)
  Native.table_set(READY, st.slot, 1)
  ready_slot = st.slot
  return true
end

--- Whether the list builds take the stored grades of slot `slot` from the table now.
function M.ready(slot) return ready_slot ~= nil and ready_slot == slot end

--- Fills the table once store `st` can be Ready (its slot's cards were not read at the last fill).
function M.ensure(st)
  if st and ready_slot ~= st.slot and not st.waiting and Keys.ready() then M.fill(st) end
end

--- Move `s` of saved player `c` (a handle) of store `st` is at grade `g` now.
function M.set(st, c, s, g)
  if ready_slot == nil or ready_slot ~= st.slot then return end
  local want = Records.grade_for(s, g)
  c, s = u32(c), u32(s)
  Native.table_set(GRADES, { st.slot, c, s }, want > 0 and want or nil)
  held[c] = held[c] or {}
  held[c][s] = want > 0 or nil
end

--- A new card took handle `c`: the grades of the released card that held it leave the table. A new card has a card id of
--- its own (docs/framework/card-id.md), so the store has none for it yet. The rest of the table stays: filling it again
--- walked every card of the store at each join (14 ms each, 236 ms for the 16 of a team dock, owner log 2026-12-22).
function M.joined(c)
  c = u32(c)
  for s in pairs(ready_slot ~= nil and held[c] or {}) do Native.table_set(GRADES, { ready_slot, c, s }, nil) end
  held[c] = nil
end

return M
