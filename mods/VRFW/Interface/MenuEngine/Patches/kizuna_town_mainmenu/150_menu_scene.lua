-- menu_scene (VRFW, docs/framework/menu-scene.md «Walkable scenes», walk_pause_rows): the retail Kizuna town pause menu
-- as a walkable scene's Start menu. The scene's field mode routes Start here (menus.main_menu); while the walk runs the
-- menu shows the scene's walk_pause_rows of its retail list, and its leave row («Abandonar ciudad») asks whether to go
-- back to the main menu: yes hands the walk over to it as Start did before (VRFW.menu_scene_hand_over), no leaves the
-- pause menu open over the walk. The retail way back to Kizuna station never runs.
-- The patch runs once the game has matched this menu's script, which can be after its OnInit: every hook asks the scene
-- itself (walk_rows) instead of a state set at OnInit.
if type(VRFW.host) == "table" and type(VRFW.host.on) == "function" then
  local STEM, ID = "kizuna_town_mainmenu", "VRFW.menu_scene.pause."
  local P = {
    MENU = VRFW.crc32("kizuna_town_mainmenu"),
    LIST = VRFW.crc32("mainmenu90_12_kizuna_station_top_list_item_small"),
    -- the retail leave row's two menu objects (OnDecideFocus opens its leave window for either)
    LEAVE = { [VRFW.crc32("kizuna_town_top_menu")] = true, [2853533467] = true },
    STATE = VRFW.commands.VRFW_MENU_SCENE_STATE,   -- () -> state, key, …
    SCENE = VRFW.commands.VRFW_MENU_SCENE,         -- (key) -> table | ""
    CLOSE = VRFW.commands.CLOSE_MENU_OBJECT,
    TEXT_GET = VRFW.commands.TEXT_GET,
    -- the help band under the list and its text mesh, and the menu command that writes a mesh's text
    GUIDE = VRFW.crc32("mainmenu90_05_content_guide_line01"), GUIDE_MESH = VRFW.crc32("_text_guide01"),
    SET_TEXT = VRFW.commands.SET_MENU_TEXT_STRING,   -- menu (layer, mesh, text, instance)
    LEAVE_HELP = VRFW.crc32("vrfw_walk_leave_help"),   -- Interface/MenuEngine/Texts/walk_pause.toml
    LEAVE_ASK = VRFW.crc32("vrfw_walk_leave_ask"),
  }
  local log = VRFW.logger.new("menu_scene, kizuna_town_mainmenu")
  local pause = { co = nil, logged = false }

  -- The walk's pause rows when this menu is open over a walkable scene that declares them; nil otherwise (retail).
  local function walk_rows()
    local state, key = VRFW.host.command(P.STATE)
    if state ~= "walking" then return nil end
    local sc = VRFW.host.command(P.SCENE, key)
    if type(sc) ~= "table" or type(sc.walk_pause_rows) ~= "table" or #sc.walk_pause_rows == 0 then return nil end
    if not pause.logged then
      pause.logged = true
      log("over the walkable scene", key, ":", #sc.walk_pause_rows, "row(s) of the retail list")
    end
    return sc.walk_pause_rows
  end

  -- Whether row `index` of the list (0-based, as the menu's own calls count it) is the retail leave row.
  local function is_leave(layer, index)
    if type(GetListItemInfo) ~= "function" then return false end
    local info = GetListItemInfo(layer or P.LIST, index)
    return type(info) == "table" and P.LEAVE[info.menuObjectName] == true
  end

  VRFW.host.on(STEM, "GetListItemListOrderTable", { id = ID .. "rows", phase = "around", fn = function(nxt, ...)
    local rows = walk_rows()
    if rows then return rows end
    return nxt(...)
  end })

  -- The leave row's help line says where it goes: the main menu.
  VRFW.host.on(STEM, "GetListItemInfo", { id = ID .. "leave_info", phase = "around", fn = function(nxt, layer, index, ...)
    local info = nxt(layer, index, ...)
    if type(info) ~= "table" or not P.LEAVE[info.menuObjectName] or not walk_rows() then return info end
    local copy = {}
    for k, v in pairs(info) do copy[k] = v end
    copy.explanationTextName = P.LEAVE_HELP
    return copy
  end })

  VRFW.host.on(STEM, "UpdateContentGuide", { id = ID .. "leave_guide", phase = "around", fn = function(nxt, index, ...)
    local r = table.pack(nxt(index, ...))
    if walk_rows() and is_leave(P.LIST, index) then
      funcLuaMenuCommand(P.SET_TEXT, P.GUIDE, P.GUIDE_MESH, VRFW.host.command(P.TEXT_GET, P.LEAVE_HELP) or "", 0)
    end
    return table.unpack(r, 1, r.n)
  end })

  VRFW.host.on(STEM, "OnDecideFocus", { id = ID .. "leave", phase = "around", fn = function(nxt, layer, index, ...)
    -- while the question or the hand-over runs, further presses are swallowed (the menu's input state is left to the engine)
    if pause.co ~= nil then return end
    if layer == P.LIST and walk_rows() and is_leave(layer, index) then
      pause.co = coroutine.create(function()
        local text = VRFW.host.command(P.TEXT_GET, P.LEAVE_ASK)
        if not VRFW.question.ask(type(text) == "string" and text or "") then
          log("«Leave town» on the walk: no, the pause menu stays")
          return
        end
        local sc = VRFW.menu_scene_hand_over(log)
        if sc == nil then return end
        funcLuaCommand(P.CLOSE, P.MENU)
        log("«Leave town» on the walkable scene", sc.key, ": yes, hand-over asked, the pause menu closed")
      end)
      return
    end
    return nxt(layer, index, ...)
  end })

  VRFW.host.on(STEM, "Step", { id = ID .. "step", phase = "after", fn = function()
    if pause.co == nil then return end
    local ok, err = coroutine.resume(pause.co)
    if not ok then log("«Leave town» failed:", tostring(err)) end
    if not ok or coroutine.status(pause.co) == "dead" then pause.co = nil end
  end })

  VRFW.host.on(STEM, "FinalizeMenu", { id = ID .. "closed", phase = "after", fn = function()
    pause.co, pause.logged = nil, false
  end })
end
