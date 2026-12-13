-- Lua save migration (owner rule 2026-12-02: a migration runs in Lua only when the values it needs live only in game
-- memory): version 1 of team_planner.json keyed a dock squad by bank page and team set; version 2 keys it by the team
-- template the dock holds, which only the loaded slot knows (BasicQOL.TemplateOfDock). Runs once, at the first read of
-- a version 1 file after the slot's templates are in memory (docs/mods/basicqol.md B5).

local Plans = require "lib/team_plans"

local M = {}

--- Whether the plan file `f` is version 1 and the slot's dock templates can be read now.
function M.due(f, first_dock)
  return f ~= nil and f.version == Plans.OLD_VERSION and BasicQOL.TemplateOfDock(first_dock) ~= nil
end

--- Keys the dock squads of version 1 file `f` again: page 0 goes to the template its dock holds now, the squads of other
--- pages are dropped (their banks are gone). Marks `f` version 2 and dirty; logs the counts with `info`.
function M.rekey(f, info)
  local plans, moved, dropped = {}, 0, 0
  for k, squad in pairs(f.plans) do
    local page, set, ty = Plans.parse_squad_key(k)
    local template = page == 0 and BasicQOL.TemplateOfDock(set) or nil
    if template then
      plans[Plans.squad_key(template, 0, ty)] = squad
      moved = moved + 1
    elseif page == 0 then
      plans[k] = squad
    else
      dropped = dropped + 1
    end
  end
  f.plans, f.version, f.dirty = plans, Plans.FILE_VERSION, true
  info(string.format("slot %d: plans keyed by team template (%d dock squad(s), %d of old bank pages dropped)", f.slot, moved, dropped))
end

return M
