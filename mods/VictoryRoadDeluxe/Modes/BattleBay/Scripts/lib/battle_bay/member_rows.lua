-- Victory Road Deluxe, Battle Bay part: a team's member rows in memory (team_config, VRFW.catalogue.member_rows), read and
-- written in place: the Draft writes its picks over the Draft tile's rows, the Active team its line-up over a tile's rows.
local Rows = {}

-- The member rows of `team`: { { slot, param, uid, loadout, captain, address } ..., record = its team record }; nil, why.
function Rows.read(team)
  local slice, why = VRFW.catalogue.member_rows(team)
  if not slice then
    return nil, why
  end
  local out = { record = slice.record }
  for _, address in ipairs(slice.rows) do
    -- the whole row in one guarded read (a Draft pool build reads the rows of every Battle Bay squad)
    local row = VRFW.memory.read_struct("MemberRow", address)
    local slot, param, uid = row and row.Slot, row and row.Param, row and row.Uid
    if slot == nil or param == nil or uid == nil then
      return nil, "row unreadable"
    end
    out[#out + 1] = { slot = slot, param = param, uid = uid, loadout = row.Loadout, captain = row.Captain, address = address }
  end
  return out
end

-- Writes card `id` (and loadout row `loadout`, when given) on member row `row`; true when every field was written.
function Rows.write(row, id, loadout)
  local view = VRFW.memory.struct("MemberRow", row.address)
  if not view then
    return false
  end
  local card_written = pcall(function() view.Param = id end)
  local uid_written = pcall(function() view.Uid = id end)
  local loadout_written = true
  if type(loadout) == "number" then
    loadout_written = pcall(function() view.Loadout = loadout end)
  end
  return card_written and uid_written and loadout_written
end

-- Makes member row `row` the captain's (`on`) or not; true when it is so.
function Rows.write_captain(row, on)
  local flag = on and 1 or 0
  if row.captain == flag then
    return true
  end
  local view = VRFW.memory.struct("MemberRow", row.address)
  return view ~= nil and pcall(function() view.Captain = flag end)
end

return Rows
