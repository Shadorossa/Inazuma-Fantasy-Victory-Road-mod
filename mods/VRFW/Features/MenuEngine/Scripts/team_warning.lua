-- vrfw: order = 455
-- Team warning (docs/framework/team-warning.md): what the team warning window shows, set by the menu that opens it
-- (VRFW.team_warning.show, Features/MenuEngine/Patches/all/083_team_warning.lua) and served with the window's layout to
-- the screen (Features/MenuEngine/Menus/team_warning). Menus live in other Lua VMs: the contents travel here.
--- Internal: The team warning service of the script VM, answered by the CMND_VRFW_TEAM_WARNING* commands.
VRFW.team_warnings = VRFW.team_warnings or {}

local info, warn = VRFW.logger("team_warning")

-- The window's name: its section of VRFW's options.toml ([config.team_warning]: the layout and the names the menus
-- share) and the screen of its pictures (screen art).
local NAME = "team_warning"

local current = nil           -- the window being shown: { title, lines = { ... }, count, hint, set, team, marks, card }

local function str(value)
  return type(value) == "string" and value or ""
end

--- CMND_VRFW_TEAM_WARNING_SET(title, lines, count, hint, set, team, marks, card) -> true: the contents of the next
--- window.
--- `lines` = the rule lines, one per "\n"; `count` = the line under them (how many players break the rule, "" = none);
--- `hint` = the last line; `set` / `team` = the team set and team type whose lineup is drawn; `marks` = the handles of
--- the players to mark, "%.0f" numbers joined by ","; `card` = the rule card as VRFW.team_warning.encode wrote it ("" =
--- the window without a rule card), kept as text for the screen.
function VRFW.team_warnings.set(title, lines, count, hint, set, team, marks, card)
  local list = {}
  for line in (str(lines) .. "\n"):gmatch("(.-)\n") do
    if line ~= "" then
      list[#list + 1] = line
    end
  end
  current = {title = str(title), lines = list, count = str(count), hint = str(hint), set = tonumber(set) or -1,
    team = tonumber(team) or 0, marks = str(marks), card = str(card)}
  info(string.format("set: %d line(s), set %d team %d, marks %s", #list, current.set, current.team,
    current.marks ~= "" and current.marks or "-"))
  return true
end

--- CMND_VRFW_TEAM_WARNING() -> the window { title, lines, count, hint, set, team, marks, card, name, layout }; nil when no
--- window was set.
function VRFW.team_warnings.get()
  if current == nil then
    warn("get: no window set")
    return nil
  end
  local layout = VRFW.config(NAME, {})
  return {title = current.title, lines = current.lines, count = current.count, hint = current.hint, set = current.set,
    team = current.team, marks = current.marks, card = current.card, name = NAME,
    layout = type(layout) == "table" and layout or {}}
end
