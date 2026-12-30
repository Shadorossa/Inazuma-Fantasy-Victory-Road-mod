--- Advanced: Library: the passive data of a player in the native online match manifest (docs/framework/online.md §3.2).
--- Each PC sends what only its own save holds about its players: the passive slots as its slot readers answer them
--- (the passive configuration, a card build) and the worn equipment, keyed by actor handle (the same player on both PCs).
local M = {}

--- Advanced: The manifest field: "<chara_param>|<passive>:<open>,... (one per slot)|<item>,<item>,<item>,<item>".
M.KEY = "VRFW.passive_slots"

--- Advanced: The value of a player of card `param` with `slots` ({ { passive, open (0 / 1) } x slots }) and `worn`
--- (his 4 equipment items, 0 = empty).
function M.encode(param, slots, worn)
  local parts, items = {}, {}
  for k, s in ipairs(slots) do parts[k] = VRFW.ids.decimal_text(s[1]) .. ":" .. VRFW.ids.decimal_text(s[2]) end
  for k = 1, 4 do items[k] = VRFW.ids.decimal_text(worn[k] or 0) end
  return table.concat({ VRFW.ids.decimal_text(param), table.concat(parts, ","), table.concat(items, ",") }, "|")
end

--- Advanced: param, slots, worn of a value; nil when it is not one of `count` slots.
function M.decode(v, count)
  local param, rest, items = string.match(v or "", "^(%d+)|([%d:,]*)|([%d,]*)$")
  if not param then return nil end
  local slots, worn = {}, {}
  for id, open in string.gmatch(rest, "(%d+):(%d)") do slots[#slots + 1] = { tonumber(id), tonumber(open) } end
  for id in string.gmatch(items, "(%d+)") do worn[#worn + 1] = tonumber(id) end
  if #slots ~= count or #worn ~= 4 then return nil end
  return tonumber(param), slots, worn
end

--- Advanced: The 4 equipment items the other PC's player `actor` (actor handle) wears, as its manifest sent them (those
--- of the card he changed into while his change runs here); nil outside a native online match or when it sent none.
--- Call: in a handler, in a match.
function M.worn(actor)
  local v = VRFW.native_online.change_passives(actor) or VRFW.native_online.value(M.KEY, actor)
  if not v then return nil end
  local _, _, worn = M.decode(v, VRFW.passive_config.rules.N_SLOTS)
  return worn
end

return M
