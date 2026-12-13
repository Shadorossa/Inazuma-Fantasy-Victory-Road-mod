-- vrfw: order = 1031
-- Hidden list rows: the VRFW.Menu.HiddenListRow declarations of the active mods (docs/framework/hidden-list-rows.md),
-- answered to the list rows of the menus (Patches/all/067_list_rows.lua) by CMND_VRFW_HIDDEN_LIST_ROWS.

--- Internal: The declared hidden list rows of the script VM.
VRFW.hidden_list_row_decls = VRFW.hidden_list_row_decls or {}

local D = VRFW.declarations
local _, warn = VRFW.logger("hidden_list_rows")

local TYPE = "VRFW.Menu.HiddenListRow"
local ROWS = nil   -- { { key, list, row } } in load order

--- CMND_VRFW_HIDDEN_LIST_ROWS() -> array of the declared rows { key, list, row }.
function VRFW.hidden_list_row_decls.all()
  if ROWS then return ROWS end
  ROWS = {}
  local schema, why = D.schema(TYPE)
  if not schema then
    warn(tostring(why))
    return ROWS
  end
  for _, d in ipairs(D.load(schema, warn)) do
    -- the rule's name is the record's own id (<mod>.<id>): `d.key` names only records keyed by `name`, so it is nil for
    -- this entry, and VRFW.list_rows.hide refused every declared row without an id (the «Mejorar» row stayed listed)
    if d.entry == "HiddenListRow" then
      ROWS[#ROWS + 1] = { key = d.mod .. "." .. tostring(d.v.id), list = d.v.list, row = d.v.row }
    end
  end
  return ROWS
end
