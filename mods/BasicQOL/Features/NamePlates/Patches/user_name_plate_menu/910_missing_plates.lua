-- Missing nameplates and medals of the «Nameplate» screen (docs/mods/basicqol.md «Missing nameplates»). The lists hold
-- them already (Features/NamePlates/Scripts/name_plates.lua): here their rows are dimmed as any other missing item, have
-- no «!», and Accept on one opens «How to get it» (VRFW.how_to_get) instead of putting it on. Event-driven: the game's own
-- row updates, the press, and the return from a shop.
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if BasicQOL.missing_plates == nil then
  local OWNER = "BasicQOL.missing_plates"
  local M = { asked = {} }     -- asked: item -> whether it is missing, asked once until the player comes back from a shop
  BasicQOL.missing_plates = M

  local wrap = VRFW.host.wrap_once
  local MENU = VRFW.crc32("user_name_plate_menu")
  -- The colour preset of a row's object; its text is dimmed apart.
  local LOOK = {material = "gray_out", text_nodes_focused = {}, text_nodes_unfocused = {}}
  -- The two lists, by the end of the names of their functions: the row's picture layer and its text node.
  local LISTS = {
    NamePlate = {layer = VRFW.crc32("soccer00_40_username"), text = VRFW.crc32("_text_username01"), rows = {}},
    UserTitle = {layer = VRFW.crc32("soccer00_43_user_title_item"), text = VRFW.crc32("_text_usertitle01"), rows = {}},
  }

  local function missing(item)
    if type(item) ~= "number" or item == 0 then
      return false
    end
    if M.asked[item] == nil then
      M.asked[item] = VRFW.host.command(VRFW.commands.BASICQOL_NAME_PLATE_MISSING, item) == true
    end
    return M.asked[item]
  end

  -- Row instance `instance` of `list` as its item is: dimmed, or in the game's own look when it was dimmed before.
  local function paint(list, instance, item)
    local row = list.rows[instance] or {}
    list.rows[instance] = row
    row.item = item
    local dim = missing(item)
    if dim or row.dim then
      VRFW.disabled_rows.paint(list.layer, instance, dim, LOOK)
      VRFW.disabled_rows.dim_text(list.layer, instance, list.text, dim)
    end
    row.dim = dim
  end

  -- The player may have bought some of them.
  local function look_again()
    M.asked = {}
    for name, list in pairs(LISTS) do
      for instance, row in pairs(list.rows) do
        if row.dim then
          paint(list, instance, row.item)
          _ENV["UpdateNewIcon_" .. name](instance, row.item)
        end
      end
    end
  end

  -- The window waits over this screen's frames, and the retail script has no frame step of its own.
  if type(Step) ~= "function" then
    wrap("Step", OWNER .. ".frames", function(retail, ...)
      return retail(...)
    end, {create = true})
  end

  wrap("OnInit", OWNER, function(retail, ...)
    M.asked = {}
    for _, list in pairs(LISTS) do
      list.rows = {}
    end
    return retail(...)
  end)

  for name, list in pairs(LISTS) do
    wrap("UpdateListItem_" .. name, OWNER, function(retail, layer, instance, item, ...)
      retail(layer, instance, item, ...)
      paint(list, instance, item)
    end)
    wrap("GetNewFlag_" .. name, OWNER, function(retail, item, ...)
      return not missing(item) and retail(item, ...)
    end)
    wrap("SetNewFlag_" .. name, OWNER, function(retail, item, ...)
      if not missing(item) then
        return retail(item, ...)
      end
    end)
    -- The one place where a press puts on the focused one.
    wrap("SetActive" .. (name == "NamePlate" and "UserNamePlate" or name), OWNER, function(retail, item, ...)
      if missing(item) then
        VRFW.how_to_get.start(item, {menu = MENU, back = look_again})
        return
      end
      return retail(item, ...)
    end)
  end
end
