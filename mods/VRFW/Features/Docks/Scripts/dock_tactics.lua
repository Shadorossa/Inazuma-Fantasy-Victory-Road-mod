-- vrfw: order = 445
-- VRFW's scripts of Teams Docks: `order` keeps the framework's one dispatch order over all its script folders (the former
-- Framework/Scripts name order, docs/internal/scripts.md).
-- Team dock tactic rows: how many rows the «TÁCTICAS» panel of the team dock shows (docs/framework/limits.md
-- «Team dock tactic rows»). The value is data: `dock_tactic_rows` of `[defaults.limits.limits]`, the maximum over the
-- framework (retail 3) and every active mod. The engine keeps 4 tactic slots per team (TeamInfo +0x2A8, the match
-- team record +0xF00); slot 3 is the team's super tactic in the match, so a row past the third is shown locked (never
-- picked, edited or written) unless the fourth tactic slot is on now (the library VRFW.fourth_tactic.usable, read in
-- this script's own VM; docs/framework/fourth-tactic.md): then the fourth row is a normal tactic row. The menus ask CMND_VRFW_DOCK_TACTIC_ROWS.

VRFW.dock_tactics = VRFW.dock_tactics or {}

local info, warn = VRFW.logger("dock_tactics")

local DEFAULTS, KEY = "limits", "dock_tactic_rows"
local RETAIL_ROWS, ENGINE_SLOTS = VRFW.fourth_tactic.RETAIL_SLOTS, VRFW.fourth_tactic.ENGINE_SLOTS

local rows = nil
local said = nil   -- the editable rows and their reason last logged

local function declared(data)
  local l = type(data) == "table" and data.limits
  return type(l) == "table" and l[KEY] or nil
end

local function effective()
  local best, who, n = RETAIL_ROWS, "retail", 0
  for _, f in ipairs(VRFW.declarations.defaults(DEFAULTS)) do
    local v = declared(f.data)
    if v ~= nil then
      n = n + 1
      if type(v) ~= "number" or v ~= math.floor(v) or v < 1 then
        warn(string.format("[limits] %s of %s = %s: not a positive integer, ignored", KEY, tostring(f.mod), tostring(v)))
      elseif v > best then
        best, who = v, f.mod
      end
    end
  end
  if best > ENGINE_SLOTS then
    warn(string.format("[limits] %s = %d of %s: the engine keeps %d tactic slots, clamped", KEY, best, who, ENGINE_SLOTS))
    best = ENGINE_SLOTS
  end
  info(string.format("team dock tactic rows = %d (%s; %d declaration(s); rows past %d shown locked unless the fourth tactic slot is on)",
    best, who, n, RETAIL_ROWS))
  return best
end

--- Advanced: The answer of CMND_VRFW_DOCK_TACTIC_ROWS: rows shown, rows that can be edited (the retail 3, every row
--- while the fourth tactic slot is on), the retail rows (the plates the dock opens itself).
function VRFW.dock_tactics.rows()
  if rows == nil then
    rows = effective()
  end
  local four, why = VRFW.fourth_tactic.usable()
  local editable = four and rows or math.min(rows, RETAIL_ROWS)
  -- Logged when the answer changes (the dock asks at each open of its tactics panel), with why the fourth row is locked.
  local now = editable .. " " .. tostring(why)
  if now ~= said then
    said = now
    info(string.format("team dock: %d of %d tactic rows editable (%s: %s)", editable, rows,
      four and "fourth tactic slot on" or "fourth tactic slot off", tostring(why)))
  end
  return rows, editable, RETAIL_ROWS
end
