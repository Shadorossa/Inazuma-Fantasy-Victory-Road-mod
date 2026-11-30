--- Advanced: Library: a showroom source's entries and collector ranks packed for CMND_VRFW_SHOWROOM_LOAD
--- (docs/framework/showroom.md §2; the wire format is the Rust side's, crates/vrfw/game/services/src/services/showroom/mod.rs).
local M = {}

-- The separators of the packed arguments (the Rust side's RECORD and FIELD).
local RECORD, FIELD = ";", ","

-- `true` / `false` as the wire's flag.
local function flag(b)
  return b and "1" or "0"
end

-- A whole number at least 0 for the wire.
local function whole(n)
  return string.format("%d", math.max(0, math.floor(tonumber(n) or 0)))
end

--- Advanced: The entries `list` ({ { key, group, rank, done, goal, earned, claimable, hidden } … }, group 1-based) as
--- the `entries` argument of CMND_VRFW_SHOWROOM_LOAD; their order is the entry numbers the commands answer.
function M.pack_entries(list)
  local out = {}
  for i, e in ipairs(list) do
    out[i] = table.concat({ tostring(e.key), whole(e.group), string.format("%d", math.floor(tonumber(e.rank) or 0)),
      whole(e.done), whole(e.goal), flag(e.earned), flag(e.claimable), flag(e.hidden) }, FIELD)
  end
  return table.concat(out, RECORD)
end

--- Advanced: The collector ranks `list` ({ { letter, min_percent } … }) as the `ranks` argument of
--- CMND_VRFW_SHOWROOM_LOAD.
function M.pack_ranks(list)
  local out = {}
  for i, r in ipairs(list) do
    out[i] = tostring(r.letter) .. FIELD .. whole(r.min_percent)
  end
  return table.concat(out, RECORD)
end

--- Advanced: The layout places `list` ({ { x, row } … }, the reading order) as the `places` argument of
--- CMND_VRFW_SHOWROOM_LOAD.
function M.pack_places(list)
  local out = {}
  for i, p in ipairs(list) do
    out[i] = tostring(tonumber(p.x) or 0) .. FIELD .. string.format("%d", math.floor(tonumber(p.row) or 1))
  end
  return table.concat(out, RECORD)
end

return M
