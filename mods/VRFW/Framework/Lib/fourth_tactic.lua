--- Advanced: Library: whether a mod asks for the fourth tactic slot now (docs/framework/fourth-tactic.md). Each script
--- runs in its own Lua state, so the rule lives here and every script reads it: the fourth tactic script
--- (Features/MatchRules/Scripts/fourth_tactic.lua) at each match request, the dock tactic rows
--- (Features/Docks/Scripts/dock_tactics.lua) at each open of the dock's tactics panel.

local M = {}

--- Advanced: The special tactic slots a team has in the game's records: the retail ones, and with the slot the game keeps
--- for the random super tactic (the fourth tactic).
M.RETAIL_SLOTS, M.ENGINE_SLOTS = 3, 4

local DEFAULTS = "fourth_tactic"

local warned = {}   -- declarations already reported as bad (per VM)
local warn = nil

--- Advanced: The mods that ask for the fourth tactic now: `[defaults.fourth_tactic] when_option = "<row>"` with that
--- option row on.
function M.asking_mods()
  local out = {}
  for _, f in ipairs(VRFW.declarations.defaults(DEFAULTS)) do
    local row = type(f.data) == "table" and f.data.when_option or nil
    if type(row) ~= "string" or row == "" then
      if not warned[f.mod] then
        warned[f.mod] = true
        warn = warn or select(2, VRFW.logger("fourth_tactic"))
        warn(string.format("[defaults.%s] of %s: when_option is not a row name, ignored", DEFAULTS, tostring(f.mod)))
      end
    else
      local value = VRFW.option(f.mod .. "." .. row)
      if value == true or (tonumber(value) or 0) ~= 0 then
        out[#out + 1] = f.mod
      end
    end
  end
  return out
end

--- Advanced: Whether the dock's fourth tactic row can be edited now (a mod asks for the fourth tactic), then why: the
--- asking mods or "no mod asks for it".
function M.usable()
  local mods = M.asking_mods()
  if #mods == 0 then
    return false, "no mod asks for it"
  end
  return true, table.concat(mods, ", ")
end

--- Advanced: The special tactics a team plays now: every slot of the record while the fourth tactic is on, else the
--- retail ones.
function M.slots()
  return M.usable() and M.ENGINE_SLOTS or M.RETAIL_SLOTS
end

return M
