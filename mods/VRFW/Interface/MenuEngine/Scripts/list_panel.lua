-- List panel (docs/framework/list-panel.md): the rows a menu sets before it opens the list panel screen
-- (vrfw_list_panel_menu), served to that screen with the panel's layout. Game Lua sets them one command at a time
-- (VRFW.list_panel.show, Interface/MenuEngine/Patches/all/083_list_panel.lua); the screen reads them back by index.
--- Internal: The list panel service of the script VM, answered by the CMND_VRFW_LIST_PANEL* commands.
VRFW.list_panels = VRFW.list_panels or {}

local info, warn = VRFW.logger("list_panel")

-- The panel's name: its section of VRFW's options.toml ([config.list_panel]: the layout and the names the menus share)
-- and the screen of its pictures (screen art).
local NAME = "list_panel"

local current = nil           -- the panel being set or shown: { focus, marked, rows = { row... } }

local function layout()
  local section = VRFW.config(NAME, {})
  return type(section) == "table" and section or {}
end

local function whole(value)
  local n = tonumber(value)
  return n ~= nil and math.floor(n) or 0
end

--- CMND_VRFW_LIST_PANEL_BEGIN(focus, marked) -> true: starts a panel whose rows follow (one ADD each); `focus` is the
--- row focused at open, `marked` the row with the tick (0 = none).
function VRFW.list_panels.begin(focus, marked)
  current = { focus = whole(focus), marked = whole(marked), rows = {} }
  return true
end

--- CMND_VRFW_LIST_PANEL_ADD(label, header, ticked, note) -> true when the row was added; false without BEGIN or past
--- max_rows. `header` makes the row a group's title (no plate, never focused nor picked), `ticked` gives the row a tick
--- of its own (one per group), `note` is a text at the row's right (a count).
function VRFW.list_panels.add(label, header, ticked, note)
  if current == nil then
    warn("add: no panel begun")
    return false
  end
  local most = whole(layout().max_rows)
  if #current.rows >= most then
    warn(string.format("add: the panel holds %d rows at most: row %q left out", most, tostring(label)))
    return false
  end
  current.rows[#current.rows + 1] = { label = type(label) == "string" and label or "", header = header == true,
    ticked = ticked == true, note = type(note) == "string" and note or "" }
  return true
end

--- CMND_VRFW_LIST_PANEL(i) -> row i ({ label, header, ticked, note }); i = 0 the header ({ name, focus, marked, count,
--- layout }); nil when no panel was begun.
function VRFW.list_panels.get(i)
  if current == nil then return nil end
  i = whole(i)
  if i ~= 0 then return current.rows[i] end
  local count = #current.rows
  local focus = (current.focus >= 1 and current.focus <= count) and current.focus or 1
  info(string.format("panel read: %d row(s), focus %d, marked %d", count, focus, current.marked))
  return { name = NAME, focus = focus, marked = current.marked, count = count, layout = layout() }
end
