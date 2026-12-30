-- vrfw: order = 450
-- List panel (docs/framework/list-panel.md): the rows a menu sets before it opens the list panel screen
-- (vrfw_list_panel_menu), served to that screen with the panel's layout. Game Lua sets them one command at a time
-- (VRFW.list_panel.show, Features/MenuEngine/Patches/all/083_list_panel.lua); the screen reads them back by index.
--- Internal: The list panel service of the script VM, answered by the CMND_VRFW_LIST_PANEL* commands.
VRFW.list_panels = VRFW.list_panels or {}

local info, warn = VRFW.logger("list_panel")

-- The panel's name: its section of VRFW's options.toml ([config.list_panel]: the layout and the names the menus share)
-- and the screen of its pictures (screen art).
local NAME = "list_panel"

local current = nil           -- the panel being set or shown: { focus, marked, layout, title, rows = { row... } }

-- The panel's layout: [config.list_panel], with the numbers of its [config.list_panel.layouts.<name>] table over it
-- when the panel names one (the quick settings panel); nil when the panel names a layout the section lacks.
local function layout(name)
  local section = VRFW.config(NAME, {})
  section = type(section) == "table" and section or {}
  local out = {}
  for k, v in pairs(section) do
    if k ~= "layouts" then out[k] = v end
  end
  if name == "" then return out end
  local over = type(section.layouts) == "table" and section.layouts[name] or nil
  if type(over) ~= "table" then
    warn(string.format("layout %q: [config.list_panel.layouts.%s] is missing", name, name))
    return nil
  end
  for k, v in pairs(over) do out[k] = v end
  return out
end

local function whole(value)
  local n = tonumber(value)
  return n ~= nil and math.floor(n) or 0
end

--- CMND_VRFW_LIST_PANEL_BEGIN(focus, marked[, layout, title]) -> true: starts a panel whose rows follow (one ADD each); `focus`
--- is the row focused at open, `marked` the row with the tick (0 = none), `layout` the name of a table of
--- [config.list_panel.layouts] whose numbers the panel draws with (the quick settings panel), `title` the text on its
--- top edge (none: no title plate).
function VRFW.list_panels.begin(focus, marked, layout_name, title)
  current = { focus = whole(focus), marked = whole(marked), layout = type(layout_name) == "string" and layout_name or "",
    title = type(title) == "string" and title or "", rows = {} }
  return true
end

--- CMND_VRFW_LIST_PANEL_ADD(label, header, ticked, note, option) -> true when the row was added; false without BEGIN or
--- past max_rows. `header` makes the row a group's title (no plate, never focused nor picked), `ticked` gives the row a
--- tick of its own (one per group), `note` is a text at the row's right (a count), `option` the key of a settings row
--- the row shows and changes in place (its value at the right, its help under the rows).
function VRFW.list_panels.add(label, header, ticked, note, option)
  if current == nil then
    warn("add: no panel begun")
    return false
  end
  local most = whole((layout(current.layout) or {}).max_rows)
  if #current.rows >= most then
    warn(string.format("add: the panel holds %d rows at most: row %q left out", most, tostring(label)))
    return false
  end
  current.rows[#current.rows + 1] = { label = type(label) == "string" and label or "", header = header == true,
    ticked = ticked == true, note = type(note) == "string" and note or "", option = type(option) == "string" and option or "" }
  return true
end

--- CMND_VRFW_LIST_PANEL(i) -> row i ({ label, header, ticked, note, option }); i = 0 the header ({ name, focus, marked,
--- count, layout, title }); nil when no panel was begun.
function VRFW.list_panels.get(i)
  if current == nil then return nil end
  i = whole(i)
  if i ~= 0 then return current.rows[i] end
  local count = #current.rows
  local focus = (current.focus >= 1 and current.focus <= count) and current.focus or 1
  info(string.format("panel read: %d row(s), focus %d, marked %d", count, focus, current.marked))
  return { name = NAME, focus = focus, marked = current.marked, count = count, layout = layout(current.layout),
    title = current.title }
end
