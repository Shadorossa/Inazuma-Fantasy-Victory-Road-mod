--- Library: the checked record of a saved player, shared by the player set scripts (board_role.lua, custom_passive.lua).

local M = {}

--- The record address of saved player `hdl`, or nil when he has none or the record at `handle_field` bytes holds another handle.
function M.address(hdl, handle_field)
  local ok, r = pcall(VRFW.character.record, hdl)
  if not ok or type(r) ~= "table" or not VRFW.memory.is_pointer(r.addr) then return nil end
  if VRFW.memory.read("u32", r.addr + handle_field) ~= hdl then return nil end
  return r.addr
end

return M
