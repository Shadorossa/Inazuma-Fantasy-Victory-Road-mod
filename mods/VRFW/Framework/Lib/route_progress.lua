--- Advanced: Library: the Chronicle board's clear rules (docs/framework/route-board.md §4, unlimited-copies.md §2):
--- where a board piece save slot keeps its clear and lock bits, which pieces count for a completed Chronicle and when an
--- unlimited-copies rule holds. Pure: every read is a function the caller gives, so the framework's route progress
--- script (Features/Chronicle/Scripts/chronicle.lua) and the tests answer the same way.

local M = {}

--- Advanced: The first extended save slot: the game's flag block holds slots 0..299, a route node's slot from this one
--- keeps its bits in the save service.
M.SLOT_BASE = 300

--- Advanced: The board difficulties and the bit of each in a saved clear / lock mask.
M.DIFFICULTY_BITS = { [1] = 1, [2] = 2, [3] = 4, [4] = 8, [10] = 16, [11] = 32 }

--- Advanced: Where the bits of save slot `slot` at difficulty `d` live: "own" (an own-clear difficulty's clear, the
--- save service's `route_clear.<slot>` mask), "extended" (a slot from SLOT_BASE, the save service's `route_slot.<slot>`
--- masks) or "retail" (the game's flag block). `kind` is "clear" or "lock"; `own_clear` is the set of the own-clear
--- difficulties.
function M.source(kind, slot, d, own_clear)
  if kind == "clear" and own_clear[d] then return "own" end
  if slot >= M.SLOT_BASE then return "extended" end
  return "retail"
end

--- Advanced: True when `mask` has the bit of difficulty `d` (false for a difficulty without a bit).
function M.has(mask, d)
  local bit = M.DIFFICULTY_BITS[d]
  return bit ~= nil and math.floor((tonumber(mask) or 0) / bit) % 2 == 1
end

--- Advanced: `mask` with the bit of difficulty `d` set or cleared (unchanged for a difficulty without a bit).
function M.with(mask, d, on)
  mask = tonumber(mask) or 0
  local bit = M.DIFFICULTY_BITS[d]
  if bit == nil or M.has(mask, d) == (on == true) then return mask end
  return on and mask + bit or mask - bit
end

--- Advanced: The clear and lock masks of an extended slot's saved text ("<clear mask>,<lock mask>"); 0, 0 when unset.
function M.split(text)
  local c, l = string.match(type(text) == "string" and text or "", "^(%d+),(%d+)$")
  return tonumber(c) or 0, tonumber(l) or 0
end

--- Advanced: The text of an extended slot's clear and lock masks.
function M.join(clear, lock)
  return tostring(clear) .. "," .. tostring(lock)
end

--- Advanced: The bit of save slot `slot` at difficulty `d`. `read`: { own_clear = set of difficulties,
--- own_mask(slot) -> the saved own-clear mask, slot_text(slot) -> the saved extended text, retail(kind, slot, d) -> the
--- game's bit }. Answers the bit and its source.
function M.status(kind, slot, d, read)
  local source = M.source(kind, slot, d, read.own_clear)
  if source == "own" then return M.has(read.own_mask(slot), d), source end
  if source == "extended" then
    local c, l = M.split(read.slot_text(slot))
    return M.has(kind == "clear" and c or l, d), source
  end
  return read.retail(kind, slot, d) == true, source
end

--- Advanced: The pieces a completed Chronicle needs: every listed piece ({ piece, save slot }) with the route node's own
--- slot and difficulty when a node takes it, chain nodes left out (their chain board counts instead). `nodes`:
--- { { piece, slot, difficulty (0 = the caller's), opens a chain board }, … }. Answers { { piece, slot, difficulty or
--- nil }, … }.
function M.board_pieces(listed, nodes)
  local by_piece = {}
  for _, n in ipairs(nodes) do
    by_piece[n[1]] = n
  end
  local out = {}
  for _, p in ipairs(listed) do
    local n = by_piece[p[1]]
    if n == nil then
      out[#out + 1] = { p[1], p[2], nil }
    elseif not n[4] then
      local d = tonumber(n[3]) or 0
      out[#out + 1] = { p[1], tonumber(n[2]) or p[2], d > 0 and d or nil }
    end
  end
  return out
end

--- Advanced: The extended save slot of each loaded piece a route node with an extended slot takes: { [piece index] =
--- slot }. `loaded`: { { piece id, save slot }, … } in piece index order (index = position - 1).
function M.extended_slots(loaded, nodes)
  local index_of, out = {}, {}
  for i, p in ipairs(loaded) do
    if index_of[p[1]] == nil then index_of[p[1]] = i - 1 end
  end
  for _, n in ipairs(nodes) do
    local idx = index_of[n[1]]
    if idx ~= nil and (tonumber(n[2]) or 0) >= M.SLOT_BASE then out[idx] = n[2] end
  end
  return out
end

--- Advanced: The Chronicle's completion at difficulty `d` over `pieces` (M.board_pieces) and `chains` (board chain keys):
--- `cleared(slot, d)` and `chain_complete(key)` read the save. Answers done, have, total and the first missing one.
function M.completion(pieces, chains, d, cleared, chain_complete)
  local have, total, missing = 0, 0, nil
  for _, p in ipairs(pieces) do
    total = total + 1
    local at = p[3] or d
    if cleared(p[2], at) then
      have = have + 1
    elseif missing == nil then
      missing = string.format("piece 0x%08X slot %d difficulty %d", p[1], p[2], at)
    end
  end
  for _, key in ipairs(chains) do
    total = total + 1
    if chain_complete(key) then
      have = have + 1
    elseif missing == nil then
      missing = "chain " .. key
    end
  end
  return total > 0 and have == total, have, total, missing
end

--- Advanced: Whether an unlimited-copies rule `rule` ({ keys = { item … }, clears = { { slot, difficulty } … },
--- chronicles = difficulty or 0 }) is owned: no key and no piece named, a key item held or a named piece cleared.
--- `read`: { held(item) -> copies, cleared(slot, d) -> bool }. Answers the answer and what proved it.
function M.rule_owned(rule, read)
  if #rule.keys == 0 and #rule.clears == 0 then return true, "no key item or piece named" end
  for _, k in ipairs(rule.keys) do
    if (tonumber(read.held(k)) or 0) > 0 then return true, string.format("key item 0x%08X held", k) end
  end
  for _, c in ipairs(rule.clears) do
    if read.cleared(c[1], c[2]) then return true, string.format("slot %d cleared at difficulty %d", c[1], c[2]) end
  end
  return false, "no key item held and no named piece cleared"
end

--- Advanced: Whether rule `rule` holds (M.rule_owned and, with `chronicles`, every Chronicle completed at that
--- difficulty). `read` as M.rule_owned plus complete(d) -> done. Answers the answer and why.
function M.rule_holds(rule, read)
  local owned, why = M.rule_owned(rule, read)
  if not owned then return false, why end
  if (rule.chronicles or 0) > 0 then
    if not read.complete(rule.chronicles) then
      return false, why .. ", every Chronicle not completed at difficulty " .. rule.chronicles
    end
    why = why .. ", every Chronicle completed at difficulty " .. rule.chronicles
  end
  return true, why
end

return M
