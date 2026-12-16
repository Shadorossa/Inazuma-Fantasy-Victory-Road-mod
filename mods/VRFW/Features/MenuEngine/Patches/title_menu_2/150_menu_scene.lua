-- Advanced: menu_scene (VRFW, docs/framework/menu-scene.md "Scene actors"): a scene's people as scene characters.

VRFW.menu_scene = VRFW.menu_scene or {}
local MS = {
  FOR = VRFW.commands.VRFW_MENU_SCENE_FOR,          -- CMND_VRFW_MENU_SCENE_FOR (menu) -> key | ""
  SCENE = VRFW.commands.VRFW_MENU_SCENE,        -- CMND_VRFW_MENU_SCENE (key) -> table | ""
  REWALK = VRFW.commands.VRFW_MENU_SCENE_REWALK,  -- CMND_VRFW_MENU_SCENE_REWALK (key) -> 1 | 0, why: Back = walk again
  RESUME = VRFW.commands.VRFW_MENU_SCENE_RESUME,  -- CMND_VRFW_MENU_SCENE_RESUME (key) -> 1 | 0, why: Back = walk on, no reset
  HAND_TO = VRFW.commands.VRFW_MENU_SCENE_HAND_TO,  -- CMND_VRFW_MENU_SCENE_HAND_TO (key, menu) -> 1 | 0, why: a root menu over the map
  ROOT_ENTER = VRFW.commands.VRFW_MENU_SCENE_ROOT_ENTER,  -- CMND_VRFW_MENU_SCENE_ROOT_ENTER (menu, home stadium) -> key | "", why: load a scene for it
  RESUME_PARAM = VRFW.crc32("vrfw_menu_scene_resume"),  -- param: title_main ends the title, the field state comes back
  ROOT_OPEN = VRFW.name_ids.vrfw_menu_scene_root_open,  -- param: title_main opens the pending root menu as its top menu
  STATE = VRFW.commands.VRFW_MENU_SCENE_STATE,
  SET = VRFW.commands.VRFW_MENU_SCENE_SET,          -- CMND_VRFW_MENU_SCENE_SET (state, arg) -> 1 | 0, state
  TRAVEL = VRFW.commands.VRFW_MENU_SCENE_TRAVEL,    -- CMND_VRFW_MENU_SCENE_TRAVEL ("cancel"): the straight way in is off
  CARRY = VRFW.commands.VRFW_SLOT_CARRY,            -- CMND_VRFW_SLOT_CARRY (CARRY_OUTCOME) -> how the last kept game ended
  CARRY_OUTCOME = 3,
  CARRY_TITLE = "title",     -- that outcome: the kept game was not loaded back, the title reads the slot (save-slots.md §2.2)
  HAS_SAVE = 8577266,        -- (1) -> a save exists (the title's own test)
  FADE = VRFW.commands.FADE,          -- (1 to black | 0 in, seconds)
  VISIBLE = VRFW.commands.SET_LAYER_VISIBLE,       -- CMND_SET_LAYER_VISIBLE (layer, index, on)
  LAYER_EXISTS = VRFW.commands.IS_EXIST_LAYER,  -- CMND_IS_EXIST_LAYER (layer, index)
  MENU_EXISTS = VRFW.commands.IS_EXIST_MENU_OBJECT,  -- (menu) -> the menu object exists
  IS_MENU_OPEN = VRFW.commands.IS_EXIST_MENU,  -- CMND_IS_EXIST_MENU (menu) -> the menu is open
  CLOSE = VRFW.commands.CLOSE_MENU_OBJECT,         -- CMND_CLOSE_MENU_OBJECT (menu)
  MINIMAP = VRFW.commands.FIELD_MINIMAP_VISIBLE,      -- (on) the field's minimap shown / hidden (0x6F6550CB)
  IS_MENU = VRFW.commands.IS_EXIST_MENU,       -- CMND_IS_EXIST_MENU (menu)
  MSG_BUSY = 898725220,      -- a message window is open
  SHEET = VRFW.name_ids.title_tutorial_menu,
  GO = VRFW.name_ids.vrfw_menu_scene_go,           -- param vrfw_menu_scene_go: title_main presses Options
  OPTIONS = VRFW.name_ids.vrfw_menu_scene_options,
  HUD_OFF = VRFW.name_ids.vrfw_menu_scene_hud_off,
  TITLE_READY = VRFW.name_ids.vrfw_menu_scene_title_ready,
  CAMERA_POS = VRFW.commands.VRFW_FIELD_CAMERA_POS,
  SHOT = VRFW.commands.VRFW_MENU_SCENE_SHOT,
  SHOT_STEP = VRFW.commands.VRFW_MENU_SCENE_SHOT_STEP,
  STORY_GO = VRFW.name_ids.vrfw_menu_scene_story_continue,
  STORY_INFO = VRFW.commands.STORY_SAVE_INFO,
  SHOT_PREV = 2155540576,
  SHOT_NEXT = 951543817,     -- CMD_FUNCTION arg crc32 vrfw_menu_scene_shot_next
  UPPER = VRFW.name_ids.title00_07_item_button_upper,
  FOCUS_ACTIVE = VRFW.commands.IS_CTRL_FOCUS_ACTIVE,  -- (layer) -> the layer holds the control focus
  FOCUS_INDEX = VRFW.commands.FOCUS_INDEX,  -- (layer) -> its focused instance
  LOWER = 3873872512,        -- title00_07_item_button_lower: the lower row
  CURSOR = 24113234,         -- cmn05_01_coursor: the focus cursor
  FOCUS_MOVE = 2649971789,
  DIR_UP = 1133833840,
  DIR_LOW = 2458417313,
  KEY_HELD = VRFW.commands.KEY_HELD,
  KEY_UP = 1197218715,       -- CMD_UP
  KEY_DOWN = 3259546669,     -- CMD_DOWN
  KEY_LEFT = 2765147006,     -- CMD_LEFT
  KEY_RIGHT = 2075023265,    -- CMD_RIGHT
  -- direction keys over hotspots: a hotspot counts toward the pressed way within this angle of it (degrees, wide enough
  -- for one held direction to reach a hotspot that lies diagonally), and its angle off that way weighs as this much distance
  DIRECTION_CONE = 67.5,
  DIRECTION_ANGLE_WEIGHT = 2.0,
  CTRL_FOCUS = VRFW.commands.SET_ENABLE_CTRL_FOCUS,   -- (layer, on): the layer takes the control focus
  FOCUS_MARK = VRFW.commands.SET_FOCUS,
  TRACE = VRFW.commands.SET_LAYER_ATTACH_LOCATOR_TRACE,
  CURSOR_LOCATOR = 282284405, -- _pos_atc_cur01
  SOUND = VRFW.commands.SND_PLAY_SE,
  SOUND_MOVE = 3284053048,   -- sy0082: the title's focus move sound
  -- the mode's name: layer vrfw_ms_label (object vrfw_mp_label: the corner button's text node, its plates hidden)
  LABEL = 2134430854,        -- vrfw_ms_label
  LABEL_NODE = VRFW.name_ids._text_cmd_back01,
  LABEL_MESHES = { VRFW.name_ids._cmd_back_base01, VRFW.name_ids._cmd_back_base01_add },
  LABEL_LEFT = -384,         -- the text node's left edge in its object (px)
  LABEL_MID_Y = 144,         -- its centre line
  LAYER_NUM = VRFW.commands.GET_CREATE_LAYER_NUM,    -- (layer) -> instances
  POS = VRFW.commands.SET_LAYER_LOCAL_POS,          -- CMND_SET_LAYER_LOCAL_POS (layer, x, y, z, instance): y up
  SCALE = VRFW.commands.SET_LAYER_LOCAL_SCALE,        -- CMND_SET_LAYER_LOCAL_SCALE (layer, sx, sy, sz, instance)
  TEXT = VRFW.commands.SET_MENU_TEXT_STRING,         -- CMND_SET_MENU_TEXT_STRING (layer, node, text, instance)
  TEXT_ALPHA = VRFW.commands.SET_MENU_TEXT_ALPHA,   -- CMND_SET_MENU_TEXT_ALPHA (layer, instance, node, alpha)
  OPEN_LAYER = VRFW.commands.OPEN_LAYER,    -- (layer, instance): a scene screen's layers (VRFW.menu_scene screens)
  MESH_VISIBLE = VRFW.commands.SET_MESH_VISIBLE, -- (layer, mesh, on, instance)
  HOTSPOTS = VRFW.commands.VRFW_MENU_SCENE_HOTSPOTS,
  SCREENS = VRFW.commands.VRFW_MENU_SCENE_SCREENS,
  SHOT_TAGS = VRFW.commands.VRFW_MENU_SCENE_SHOT_TAGS,
  LAYER_ALPHA = VRFW.commands.SET_LAYER_MODEL_ALPHA,  -- CMND_SET_LAYER_MODEL_ALPHA (layer, instance, 0, alpha)
  STORY_KIND = VRFW.name_ids.vrfw_menu_scene_story_kind,
  STORY_PICK = VRFW.name_ids.vrfw_menu_scene_story_pick,
  STORY_WAIT = VRFW.name_ids.vrfw_menu_scene_story_wait,
  BIT = VRFW.commands.GET_GLOBAL_BIT_FLAG,           -- (global bit) -> set
  STORY_MODES_BIT = 750283301,
  TEXT_GET = VRFW.commands.TEXT_GET,     -- CMND_TEXT_GET (id) -> text
  TEXT_GET_KEY = VRFW.commands.VRFW_TEXT_GET,  -- CMND_VRFW_TEXT_GET (key) -> text
  TEXT_SIZE = VRFW.commands.GET_MENU_TEXT_RECT_SIZE,
  NODE_SCALE = VRFW.commands.NODE_SIZE,   -- (layer, instance, node, width, height): the text node's box
  BUZZER = 2086672038,       -- sy0003
  SELECTED_GROW = 1.15,      -- the selected hotspot's text, larger
  UNSELECTED_ALPHA = 0.8,
  FRAME = 3295131811,        -- vrfw_ms_frame
  FRAME_QUAD = 36,           -- the quad's own size (px)
  FRAME_SPRITE_NODE = VRFW.name_ids.icon_new01,   -- icon_new01: the quad's sprite
  FRAME_ATLAS = 528860506,   -- #/menu/220_img/vrfw_plain/vrfw_plain.g4tx
  FRAME_SQUARE = 1334397707, -- vrfw_plain_square (white)
  FRAME_COLOUR = { 0.32, 0.72, 1.0 },   -- the game's light blue
  FRAME_THICKNESS = 6,       -- px
  FLOOD_INSTANCE = 4,
  FLOOD_COLOUR = { 1.0, 0.96, 0.86 },   -- warm daylight
  SPRITE = 558735651,
  ROTATE = 3476640154,       -- (layer, x, y, z radians, instance)
  MAP_TAG = VRFW.commands.SET_MAP_TAG,
  DOOR_OPEN = VRFW.commands.DOOR_OPEN,
  DOOR_TYPE = VRFW.commands.GET_DOOR_TYPE,
  CHRONICLE_WAIT = VRFW.name_ids.vrfw_menu_scene_chronicle_wait,
  PENDING = VRFW.commands.VRFW_MENU_SCENE_PENDING,      -- CMND_VRFW_MENU_SCENE_PENDING (action | "")
  LEAVE_WHITE = VRFW.name_ids.vrfw_menu_scene_leave_white,
  PICK_LAYER = VRFW.name_ids.vrfw_menu_scene_pick_layer,
  PICK_INDEX = VRFW.name_ids.vrfw_menu_scene_pick_index, -- param vrfw_menu_scene_pick_index: that entry + 1
  PICK_OPTION = VRFW.name_ids.vrfw_menu_scene_pick_option,
  BB_CAMPAIGN_SAVE = VRFW.commands.GET_BB_STADIUM_CAMPAIGN_INFO,
  PICK_WAIT = VRFW.name_ids.vrfw_menu_scene_pick_wait,
  HOME = VRFW.commands.VRFW_MENU_SCENE_HOME,         -- CMND_VRFW_MENU_SCENE_HOME (key[, on]) -> 1 on the home entry
  COME_BACK = VRFW.commands.VRFW_MENU_SCENE_COME_BACK,
  PICK_RETURN = VRFW.name_ids.vrfw_menu_scene_pick_return,
  FOCUS_WAIT_FRAMES = 10,
  MENU = "title_menu_2",
  ID = "VRFW.menu_scene",
  ASK_FRAMES = 60,
  READY_FRAMES = 1800,
}

-- per menu visit: phase ask | wait_ready | requested | handed | going_up | up | off
local scene = { phase = "off", frames = 0, asks = 0, key = nil, timeout = 600, hide = {}, hidden = {}, close = {}, closed = 0, up_frames = 0,
  counts = {}, hidden_set = {}, modes = false, mode_idx = nil, cursor_hidden = false, label = nil,
  home_shot = nil, home = false, home_restore = nil, home_leave = false, focus_wait = nil }

local MS_Log = VRFW.logger.new("menu_scene, title_menu_2")

-- title_main reads the requests above only after this event (title_main/150_menu_scene.lua MT_EVENT)
local function MS_TellTitle()
  if VRFW.menu_event ~= nil then
    VRFW.menu_event.emit("VRFW.menu_scene.title_request")
  end
end

--- Advanced: Tells whether the menu scene is up; answers true or false.
function VRFW.menu_scene.is_up() return scene.phase == "up" end

--- Internal: Root menu `menu` (a name) opens over a menu scene that declares it ([[VRFW.Menu.SceneRootMenu]]), without
--- the reset, as the title's top menu (the title state and its map stay): over the scene up under this menu title_main
--- closes this menu and opens the root menu in its place (it reads the root-open param); with no scene up this title
--- loads that scene now (as a walkable scene's entry does) and the title over its map opens the root menu. Answers true
--- when one of the two goes (the caller waits: this menu closes), false otherwise (the caller takes its own way: the
--- straight reset).
function VRFW.menu_scene.open_root(menu)
  if scene.phase == "up" and scene.key then
    local ok, why = VRFW.host.command(MS.HAND_TO, scene.key, menu)
    if ok == 1 then
      VRFW.param.set(MS.ROOT_OPEN, 1)
      MS_TellTitle()
      scene.phase = "off"
      MS_Log("root menu", tostring(menu), "opens over", scene.key, "as the title's top menu (no reset)")
      return true
    end
    MS_Log("root menu", tostring(menu), "over", scene.key, "refused (", tostring(why), "): the straight reset")
    return false
  end
  if scene.phase ~= "off" then
    MS_Log("root menu", tostring(menu), ": the scene is at", scene.phase, ": the straight reset")
    return false
  end
  -- the active team's home stadium (VRFW.home_stadium providers; 0 = none): a scene with map_from = "home_stadium" loads it
  local key, why = VRFW.host.command(MS.ROOT_ENTER, menu, (VRFW.home_stadium.active()))
  if type(key) ~= "string" or key == "" then
    MS_Log("root menu", tostring(menu), ": no scene loads for it (", tostring(why), "): the straight reset")
    return false
  end
  scene.phase, scene.frames, scene.asks = "ask", 0, 0
  MS_Log("root menu", tostring(menu), ": this title loads", key, "for it (no reset)")
  return true
end
--- Advanced: Tells whether the menu scene is up on the home shot; answers true or false.
function VRFW.menu_scene.is_home() return scene.phase == "up" and scene.home == true end

VRFW.menu_scene = VRFW.menu_scene or {}
local ms_listeners = { mode_focused = {}, home_changed = {} }
--- Advanced: Registers listener fn under id for event (mode_focused or home_changed); answers true, or false for bad arguments.
function VRFW.menu_scene.on(event, id, fn)
  local list = ms_listeners[event]
  if list == nil or type(id) ~= "string" or type(fn) ~= "function" then return false end
  for i, l in ipairs(list) do
    if l.id == id then
      list[i].fn = fn
      return true
    end
  end
  list[#list + 1] = { id = id, fn = fn }
  return true
end
local function MS_Emit(event, ...)
  for _, l in ipairs(ms_listeners[event]) do
    local ok, why = pcall(l.fn, ...)
    if not ok then MS_Log("listener", l.id, event, "error:", tostring(why)) end
  end
end

-- a param cleared only when it is set (the retail way)
local function MS_Clear(k)
  if VRFW.param.has(k) then
    VRFW.param.clear(k)
  end
end

-- The field HUD is the game's again: the hide param cleared, and the field HUD menus told when it was set.
local function MS_HudBack()
  if VRFW.param.has(MS.HUD_OFF) then
    VRFW.param.clear(MS.HUD_OFF)
    VRFW.menu_event.emit("VRFW.menu_scene.hud")   -- the field HUD menus ask the hide param again (087_field_hud.lua)
  end
end

local function MS_Fail(why)
  MS_Log("FAILED:", why, "-> the retail main menu")
  MS_HudBack()
  scene.home = false
  VRFW.host.command(MS.SET, "failed", "title_menu_2: " .. tostring(why))
  MS_Clear(MS.GO)
  VRFW.host.command(MS.FADE, 0, 0.3)
  scene.phase = "off"
end

-- the menu's opening coroutine is done and nothing is open over it
local function MS_Ready()
  if VRFW.host.command(MS.MSG_BUSY) == true or VRFW.host.command(MS.IS_MENU, MS.SHEET) == true then
    return false
  end
  local h = type(VRFW.host) == "table" and VRFW.host.hosts and VRFW.host.hosts.title_menu_2
  local L = h and h.L
  if L ~= nil then
    local ok, co, t12 = pcall(function() return L.l5, L.t12 end)
    if ok then
      return co == nil or (type(t12) == "table" and t12[4] == true)
    end
  end
  return scene.frames >= 90       -- no locals: the opening coroutine's usual length
end

-- the scene's hidden layers, every instance (counted again on `recount`: a row may grow)
local function MS_Hide(recount)
  for _, id in ipairs(scene.hide) do
    local n = scene.counts[id]
    if n == nil or recount then
      n = 1
      for k = 1, 15 do
        local has = VRFW.host.menu_command(MS.LAYER_EXISTS, id, k)
        if has ~= true then break end
        n = k + 1
      end
      scene.counts[id] = n
    end
    for k = 0, n - 1 do
      VRFW.host.menu_command(MS.VISIBLE, id, k, false)
    end
    if not scene.hidden[id] then
      scene.hidden[id] = true
      MS_Log("layer", id, "hidden (the map shows through)")
    end
  end
end

-- the field's HUD menus (gauges, button guide, date, pop-ups) closed and its minimap hidden: only the map stays. Over a
-- walkable scene they stay open, every layer hidden by their own patches (the game param vrfw_menu_scene_hud_off): the
-- field state comes back under them when Back walks on without the reset (CMND_VRFW_MENU_SCENE_RESUME).
local function MS_CloseField()
  scene.seen = scene.seen or {}
  if scene.walk then
    if not scene.seen.walk then
      scene.seen.walk = true
      MS_Log("field menus kept open (hidden) over the walkable scene: Back walks on under them")
    end
    if #scene.close > 0 then VRFW.host.command(MS.MINIMAP, false) end
    return
  end
  for _, m in ipairs(scene.close) do
    local a, b = VRFW.host.menu_command(MS.MENU_EXISTS, m), VRFW.host.command(MS.IS_MENU_OPEN, m)
    if not scene.seen[m] then
      scene.seen[m] = true
      MS_Log("field menu", m, "exists:", tostring(a), "open:", tostring(b))
    end
    if a == true or b == true then
      VRFW.host.command(MS.CLOSE, m)
      scene.closed = scene.closed + 1
      if scene.closed <= 8 then
        MS_Log("field menu", m, "closed (the field HUD off under the main menu)")
      end
    end
  end
  if #scene.close > 0 then
    VRFW.host.command(MS.MINIMAP, false)
  end
end

local function MS_ReportFocus()
  if scene.phase ~= "up" or type(GetSelectItemLayerName) ~= "function" or type(GetTitleMenuItemId) ~= "function" then
    return
  end
  if scene.home then
    scene.focus = nil
    return
  end
  local okl, layer = pcall(GetSelectItemLayerName)
  if not okl or layer ~= MS.UPPER then
    scene.focus = nil              -- off the mode row: the shot stays
    return
  end
  local oki, idx = pcall(GetSelectItemIdx)
  if not oki or type(idx) ~= "number" then return end
  local wait = scene.focus_wait
  if wait then
    -- Just out of the home entry: the title's selection may still be the tile it sat on.
    if idx ~= wait.idx and scene.up_frames <= wait.last then return end
    scene.focus_wait = nil
  end
  local okt, item = pcall(GetTitleMenuItemId, idx, true)
  if not okt or type(item) ~= "number" then return end
  item = VRFW.ids.unsigned_or(item, 0)
  if item == scene.focus then return end
  scene.focus = item
  local shot = VRFW.host.command(MS.SHOT, scene.key, string.format("%.0f", item))
  MS_Log("focus: mode row tile", idx, string.format("%.0f", item), "-> shot", tostring(shot))
end

local function MS_ModeFocused(index)
  MS_Emit("mode_focused", index)
end

local function MS_SetHome(on, why)
  if not scene.home_shot then return end
  scene.home, scene.focus, scene.label = on, nil, nil
  local r = VRFW.host.command(MS.HOME, scene.key, on and 1 or 0)
  MS_Log("home entry", on and "on" or "off", "(", tostring(why), "): framework", tostring(r))
  MS_Emit("home_changed", on, why)            -- the "home_changed" event (VRFW.menu_scene.on)
end

-- the title's own selection: layer, instance
local function MS_Selected()
  if type(GetSelectItemLayerName) ~= "function" or type(GetSelectItemIdx) ~= "function" then return nil, nil end
  local okl, layer = pcall(GetSelectItemLayerName)
  local oki, idx = pcall(GetSelectItemIdx)
  return okl and layer or nil, oki and idx or nil
end

-- the instances of vrfw_ms_label (0 = the menu has no such layer: the mod's menus TOML is not installed)
local function MS_LabelCount()
  if scene.label_count == nil then
    local n = VRFW.host.menu_command(MS.LAYER_NUM, MS.LABEL)
    scene.label_count = type(n) == "number" and n or 0
    scene.label_sent = {}
    if scene.label_count == 0 then MS_Log("no layer vrfw_ms_label in this menu: no mode name, no hotspot texts") end
  end
  return scene.label_count
end

-- A label's text, scale, place, alpha and visibility go to the menu only when they differ from the last ones sent
-- (scene.label_sent[k]; MS_TextWidth and a layer callback of the label forget them): a still label sends nothing.
local function MS_Text(k, text, x, y, sx, sy, alpha)
  if k >= MS_LabelCount() then return false end
  local sent = scene.label_sent[k]
  if type(text) ~= "string" or text == "" then
    if VRFW.paint.shown(MS.LABEL, k) and (sent == nil or sent.shown ~= false) then
      VRFW.paint.show(MS.LABEL, k, false)
      VRFW.host.menu_command(MS.POS, MS.LABEL, -4000, 4000, 0, k)
      scene.label_sent[k] = { shown = false }
    end
    return true
  end
  alpha = alpha or 1
  if sent == nil or sent.shown ~= true then
    sent = { shown = true }
    scene.label_sent[k] = sent
    VRFW.host.menu_command(MS.NODE_SCALE, MS.LABEL, k, MS.LABEL_NODE, 1600, 76)   -- a box wider than any line: never squeezed
    for _, m in ipairs(MS.LABEL_MESHES) do VRFW.host.menu_command(MS.MESH_VISIBLE, MS.LABEL, m, false, k) end
  end
  if sent.text ~= text then
    VRFW.host.menu_command(MS.TEXT, MS.LABEL, MS.LABEL_NODE, text, k)
    sent.text = text
  end
  if sent.sx ~= sx or sent.sy ~= sy then
    VRFW.host.menu_command(MS.SCALE, MS.LABEL, sx, sy, 1, k)
    sent.sx, sent.sy = sx, sy
  end
  local px, py = x - MS.LABEL_LEFT * sx, -y - MS.LABEL_MID_Y * sy
  if sent.px ~= px or sent.py ~= py then
    VRFW.host.menu_command(MS.POS, MS.LABEL, px, py, 0, k)
    sent.px, sent.py = px, py
  end
  if sent.alpha ~= alpha then
    VRFW.host.menu_command(MS.TEXT_ALPHA, MS.LABEL, k, MS.LABEL_NODE, alpha)
    sent.alpha = alpha
  end
  if not sent.visible then
    VRFW.paint.show(MS.LABEL, k, true)
    sent.visible = true
  end
  return true
end

local function MS_ModeFrame()
  local layer, idx = MS_Selected()
  if layer == MS.UPPER and type(idx) == "number" then
    scene.mode_idx = idx
    if not scene.cursor_hidden or scene.up_frames % 10 == 0 then
      VRFW.host.menu_command(MS.VISIBLE, MS.CURSOR, 0, false)
      scene.cursor_hidden = true
    end
  elseif scene.cursor_hidden then
    scene.cursor_hidden = false
    VRFW.host.menu_command(MS.VISIBLE, MS.CURSOR, 0, true)
  end
  if scene.mode_idx == nil then return end
  local on_row = layer == MS.UPPER
  local want = string.format("%d:%s:%s", scene.mode_idx, tostring(on_row), tostring(scene.home))
  if want == scene.label then return end
  scene.label = want
  local name = ""
  if scene.home then
    if scene.label_on then MS_Text(0, "") end
    MS_Log("mode: the home entry", on_row and "(focused)" or "(the lower row has the focus)")
    return
  end
  if type(GetTextItemName) == "function" then
    local ok, t = pcall(GetTextItemName, scene.mode_idx, true)
    if ok and type(t) == "string" then name = t end
  end
  if scene.label_on then
    MS_Text(0, name, scene.label_x, scene.label_y, scene.label_scale, scene.label_scale, on_row and 1 or 0.6)
  end
  MS_Log("mode:", scene.mode_idx, name, on_row and "(focused)" or "(the lower row has the focus)")
end

-- the previous (-1) / next (+1) mode: the mode row's focus moves there (from the lower row too)
local function MS_ModeStep(dir)
  local n = type(GetItemButtonNum) == "function" and GetItemButtonNum(true) or 0
  if type(n) ~= "number" or n < 1 then return end
  local layer, idx = MS_Selected()
  local from = (layer == MS.UPPER and idx) or scene.mode_idx or 0
  local to = (from + dir) % n
  -- with a home entry: true = into it (past the first / last mode; the hidden focus stays), false = out of it
  local home = nil
  if scene.home_shot then
    if scene.home then
      to, home = (dir > 0 and 0 or n - 1), false
    elseif (dir > 0 and from == n - 1) or (dir < 0 and from == 0) then
      to, home = from, true
    end
  end
  if layer ~= MS.UPPER and layer ~= nil then
    VRFW.host.menu_command(MS.TRACE, layer, idx or 0, MS.CURSOR_LOCATOR, false)
    VRFW.host.menu_command(MS.CTRL_FOCUS, layer, false)
    VRFW.host.menu_command(MS.CTRL_FOCUS, MS.UPPER, true)
  end
  local was_home = scene.home
  if home ~= nil then MS_SetHome(home, dir < 0 and "previous mode key" or "next mode key") end
  if home == false then scene.focus_wait = { idx = to, last = scene.up_frames + MS.FOCUS_WAIT_FRAMES } end
  if not (layer == MS.UPPER and idx == to) then
    scene.own_move = scene.up_frames
    VRFW.host.menu_command(MS.FOCUS_MARK, MS.UPPER, to, true)
  end
  VRFW.host.command(MS.SOUND, MS.SOUND_MOVE)
  MS_Log("mode key", dir < 0 and "previous" or "next", ":", was_home and "home" or from, "->", home == true and "home" or to)
  MS_ModeFocused(home == true and -1 or to)
end

-- Advanced: A scene-reload host restores the mode through the same home/focus state used by navigation.
function VRFW.menu_scene.focus_mode(index)
  if scene.phase ~= "up" then return false end
  index = tonumber(index)
  local n = type(GetItemButtonNum) == "function" and GetItemButtonNum(true) or 0
  if not index or index ~= math.floor(index) or index < -1 or index >= n then return false end
  if index < 0 then
    if not scene.home_shot then return false end
    MS_SetHome(true, "restored after a scene reload")
    MS_ModeFocused(-1)
    return true
  end
  MS_SetHome(false, "restored after a scene reload")
  scene.home_restore, scene.home_leave, scene.focus = nil, false, nil
  scene.mode_idx = index
  scene.focus_wait = { idx = index, last = scene.up_frames + MS.FOCUS_WAIT_FRAMES }
  scene.own_move = scene.up_frames
  VRFW.host.menu_command(MS.CTRL_FOCUS, MS.UPPER, true)
  VRFW.host.menu_command(MS.FOCUS_MARK, MS.UPPER, index, true)
  MS_ModeFocused(index)
  return true
end

local function MS_HomeMove(old, new)
  local n = type(GetItemButtonNum) == "function" and GetItemButtonNum(true) or 0
  if type(n) ~= "number" or n < 1 then return false end
  local dir = ((new - old) % n) == 1 and 1 or -1
  if scene.home then
    local to = dir > 0 and 0 or n - 1
    if new == to then
      MS_SetHome(false, "left / right")
      return false
    end
    scene.home_restore, scene.home_leave = to, true
  elseif (dir > 0 and old == n - 1) or (dir < 0 and old == 0) then
    MS_SetHome(true, "left / right")
    scene.home_restore, scene.home_leave = old, false
  else
    return false
  end
  VRFW.host.command(MS.SOUND, MS.SOUND_MOVE)
  MS_Log("left / right:", old, "->", new, scene.home_leave and ("out of the home entry to " .. tostring(scene.home_restore))
    or "into the home entry")
  return true
end

-- a direction key over hotspots (defined with the hotspots below)
local MS_HotDirection

-- up / down with the mode row hidden: true = handled here (the title's own move does not run)
local function MS_ModeUpDown(dir)
  local layer, idx = MS_Selected()
  local h = scene.hot
  if h and h.active and h.keys == "direction" and layer == MS.UPPER and h.n > 1 then
    -- down with no hotspot below goes on to the lower row as the title's own down
    if MS_HotDirection(0, dir == MS.DIR_UP and -1 or 1) or dir == MS.DIR_UP then return true end
  end
  if h and h.active and h.keys == "up_down" and layer == MS.UPPER and h.n > 1 then
    local to = h.sel + ((dir == MS.DIR_UP) and -1 or 1)
    if to >= 1 and to <= h.n then
      h.sel = to
      VRFW.host.command(MS.SOUND, MS.SOUND_MOVE)
      MS_Log("hotspot", h.sel, h.list[h.sel] and h.list[h.sel].name, "(up / down)")
      return true
    end
  end
  if dir == MS.DIR_UP and layer == MS.LOWER and scene.mode_idx ~= nil then
    if VRFW.host.menu_command(MS.KEY_HELD, MS.KEY_UP) then return true end
    -- back to the mode on screen, not to the tile above
    VRFW.host.menu_command(MS.TRACE, layer, idx or 0, MS.CURSOR_LOCATOR, false)
    VRFW.host.menu_command(MS.CTRL_FOCUS, layer, false)
    VRFW.host.menu_command(MS.CTRL_FOCUS, MS.UPPER, true)
    scene.own_move = scene.up_frames
    VRFW.host.menu_command(MS.FOCUS_MARK, MS.UPPER, scene.mode_idx, true)
    VRFW.host.command(MS.SOUND, MS.SOUND_MOVE)
    return true
  end
  if (dir == MS.DIR_UP and layer == MS.UPPER) or (dir == MS.DIR_LOW and layer == MS.LOWER) then
    -- the title's target (a banner): refused when the scene hides it
    local target
    if type(GetNextFocusBannerLayerName) == "function" then
      local ok, t = pcall(GetNextFocusBannerLayerName, layer, idx or 0)
      target = ok and t or nil
    end
    if target ~= nil and scene.hidden_set[target] then return true end
  end
  return false
end

local STORY_ROW = { story_new_game = 0, story_continue = 1, story_plus = 2, story_extended = 3 }
local ACTION_TEXT = { story_new_game = 1851993283, story_continue = 2856747853, story_plus = 1003539027, story_extended = 89409320,
  chronicle_map = 365874030 }

local function MS_StorySaves()
  local _, saves = VRFW.host.command(MS.STORY_INFO)
  return tonumber(saves) or 0
end

-- the conditions a hotspot's open_group_if may name
local GROUP_CONDITIONS = {
  bb_campaign_save = function() return VRFW.host.menu_command(MS.BB_CAMPAIGN_SAVE, 0) == true end,
}

local function MS_ActionAvailable(a, saves, e)
  if a == "open_group" then
    if not e or (e.open_group or "") == "" then return false end
    local cond = e.open_group_if or ""
    if cond == "" then return true end
    local f = GROUP_CONDITIONS[cond]
    local ok, yes = pcall(f or function() return false end)
    return ok and yes == true
  end
  if a == "story_continue" then return saves > 0 end
  if a == "story_new_game" then return saves <= 0 end
  if a == "story_plus" or a == "story_extended" then return VRFW.host.command(MS.BIT, MS.STORY_MODES_BIT) == true end
  if a == "chronicle_map" then return true end
  if a == "menu_pick" then return true end
  if a == "call" then return e ~= nil and (e.call or "") ~= "" end
  if a == "tile" then return e ~= nil and (tonumber(e.tile) or 0) ~= 0 end
  return false
end

local function MS_TextOf(t, action)
  if type(t) == "string" and t ~= "" then
    local id = tonumber(t)
    if id then
      local s = VRFW.host.command(MS.TEXT_GET, id)
      if type(s) == "string" and s ~= "" then return s end
    end
    local s = VRFW.host.command(MS.TEXT_GET_KEY, t)
    if type(s) == "string" and s ~= "" then return s end
  end
  local s = VRFW.host.command(MS.TEXT_GET, ACTION_TEXT[action] or 0)
  return type(s) == "string" and s or ""
end

local function MS_FrameCount()
  if scene.frame_count == nil then
    local n = VRFW.host.menu_command(MS.LAYER_NUM, MS.FRAME)
    scene.frame_count = type(n) == "number" and n or 0
    scene.frame_sent = {}
    if scene.frame_count < 4 then MS_Log("no layer vrfw_ms_frame (4 instances) in this menu: no hotspot outline") end
  end
  return scene.frame_count
end

-- Hides every label and outline instance (VRFW.paint keeps a shown state across the title's opens): a new title or
-- a new scene starts with none shown.
local function MS_HideOwn()
  for k = 0, (scene.label_count or 0) - 1 do VRFW.paint.show(MS.LABEL, k, false) end
  for k = 0, (scene.frame_count or 0) - 1 do VRFW.paint.show(MS.FRAME, k, false) end
end

-- the outline's instances shown last frame (hidden again when not drawn)
local function MS_FrameHide(from)
  if not scene.frame_shown then return end
  for k, on in pairs(scene.frame_shown) do
    if on and (from == nil or not from[k]) then
      VRFW.paint.show(MS.FRAME, k, false)
      scene.frame_shown[k] = nil
      if scene.frame_sent then scene.frame_sent[k] = nil end
    end
  end
  if from == nil then scene.frame_shown = false end
end

-- the parts of the segment a -> b (0..1 along it) outside the boxes { x0, y0, x1, y1, … } grown by `pad` (menu px)
local function MS_SegmentOutside(ax, ay, bx, by, boxes, pad)
  local keep = { { 0, 1 } }
  for b = 1, #boxes - 3, 4 do
    local x0, y0, x1, y1 = boxes[b] - pad, boxes[b + 1] - pad, boxes[b + 2] + pad, boxes[b + 3] + pad
    -- the segment's part inside the box (Liang-Barsky)
    local t0, t1, inside = 0, 1, true
    for _, edge in ipairs({ { -(bx - ax), ax - x0 }, { bx - ax, x1 - ax }, { -(by - ay), ay - y0 }, { by - ay, y1 - ay } }) do
      local p, q = edge[1], edge[2]
      if p == 0 then
        if q < 0 then inside = false end
      else
        local r = q / p
        if p < 0 then t0 = math.max(t0, r) else t1 = math.min(t1, r) end
      end
    end
    if inside and t0 < t1 then
      local cut = {}
      for _, piece in ipairs(keep) do
        if piece[2] <= t0 or piece[1] >= t1 then
          cut[#cut + 1] = piece
        else
          if piece[1] < t0 then cut[#cut + 1] = { piece[1], t0 } end
          if piece[2] > t1 then cut[#cut + 1] = { t1, piece[2] } end
        end
      end
      keep = cut
    end
  end
  return keep
end

local function MS_FrameDraw(outline, hidden)
  if MS_FrameCount() < 4 or type(outline) ~= "table" or #outline < 8 then return MS_FrameHide() end
  local t = MS.FRAME_THICKNESS
  local boxes = type(hidden) == "table" and hidden or {}
  local pieces = {}
  for k = 0, 3 do
    local ax, ay = outline[k * 2 + 1], outline[k * 2 + 2]
    local n = (k + 1) % 4
    local bx, by = outline[n * 2 + 1], outline[n * 2 + 2]
    -- a little longer at both ends: the corners close
    local len = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
    if len > 0 then
      local ux, uy = (bx - ax) / len, (by - ay) / len
      ax, ay, bx, by = ax - ux * t / 2, ay - uy * t / 2, bx + ux * t / 2, by + uy * t / 2
      for _, part in ipairs(MS_SegmentOutside(ax, ay, bx, by, boxes, t / 2)) do
        local px, py = ax + (bx - ax) * part[1], ay + (by - ay) * part[1]
        local qx, qy = ax + (bx - ax) * part[2], ay + (by - ay) * part[2]
        if (qx - px) ^ 2 + (qy - py) ^ 2 >= 4 then pieces[#pieces + 1] = { px, py, qx, qy } end
      end
    end
  end
  local drawn, k, count = {}, 0, 0
  for _, piece in ipairs(pieces) do
    if k == MS.FLOOD_INSTANCE then k = k + 1 end
    if k >= MS_FrameCount() then break end
    local ax, ay, bx, by = piece[1], piece[2], piece[3], piece[4]
    -- a still piece sends nothing (scene.frame_sent[k]: the last piece sent, forgotten when hidden)
    local sent = scene.frame_sent[k]
    if sent == nil then
      VRFW.host.menu_command(MS.SPRITE, MS.FRAME, MS.FRAME_ATLAS, MS.FRAME_SQUARE, MS.FRAME_SPRITE_NODE, 0, k)
      VRFW.screen_kit.tint(MS.FRAME, k, MS.FRAME_COLOUR[1], MS.FRAME_COLOUR[2], MS.FRAME_COLOUR[3])
    end
    if sent == nil or sent[1] ~= ax or sent[2] ~= ay or sent[3] ~= bx or sent[4] ~= by then
      VRFW.host.menu_command(MS.SCALE, MS.FRAME, math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2) / MS.FRAME_QUAD, t / MS.FRAME_QUAD, 1, k)
      VRFW.host.menu_command(MS.ROTATE, MS.FRAME, 0, 0, math.atan2(-(by - ay), bx - ax), k)
      VRFW.host.menu_command(MS.POS, MS.FRAME, (ax + bx) / 2, -(ay + by) / 2, 0, k)
      if sent == nil then VRFW.paint.show(MS.FRAME, k, true) end
      scene.frame_sent[k] = { ax, ay, bx, by }
    end
    drawn[k] = true
    k, count = k + 1, count + 1
  end
  if count < #pieces and not scene.frame_short_logged then
    scene.frame_short_logged = true
    MS_Log("outline:", #pieces, "parts, vrfw_ms_frame draws", count, "(more instances needed)")
  end
  if type(scene.frame_shown) == "table" then MS_FrameHide(drawn) end
  scene.frame_shown = drawn
end

local function MS_EdgeTo(slot)
  local h = scene.hot
  if (h.edge_shown or 0) == (slot or 0) then return end
  if VRFW.menu_scene and VRFW.menu_scene.actor_edge then
    if (h.edge_shown or 0) ~= 0 then VRFW.menu_scene.actor_edge(h.edge_shown, false) end
    if (slot or 0) ~= 0 then VRFW.menu_scene.actor_edge(slot, true) end
  end
  h.edge_shown = slot or 0
end

local function MS_HotHide()
  local h = scene.hot
  h.outline_on = nil
  MS_EdgeTo(0)
  MS_FrameHide()
  if not h.drawn then return end
  h.drawn = false
  for i = 1, h.n or 0 do
    MS_Text(i, "")
  end
end

-- the index of the mode tile `tile` (the title's item id) on the mode row, nil when the row has no such tile
local function MS_TileIndex(tile)
  local n = type(GetItemButtonNum) == "function" and GetItemButtonNum(true) or 0
  if type(n) ~= "number" or type(GetTitleMenuItemId) ~= "function" then return nil end
  for idx = 0, n - 1 do
    local ok, item = pcall(GetTitleMenuItemId, idx, true)
    if ok and type(item) == "number" and VRFW.ids.unsigned_or(item, 0) == tile then return idx end
  end
  return nil
end

-- the name of mode tile `tile` as the title shows it ("" when unknown)
local function MS_TileName(tile)
  local idx = MS_TileIndex(tile)
  if not idx or type(GetTextItemName) ~= "function" then return "" end
  local ok, t = pcall(GetTextItemName, idx, true)
  return ok and type(t) == "string" and t or ""
end

-- the hotspot of the shot that stands for the focused mode tile (scene.focus), nil = none
local function MS_HotOfFocus(h)
  for i = 1, h.n or 0 do
    if h.list[i].tile ~= 0 and h.list[i].tile == scene.focus then return i end
  end
  return nil
end

-- the hotspots of a shot that just came: each one's action (the first available), its text, the one selected
local function MS_HotLoad(r)
  local h = scene.hot
  if r.shot ~= h.group_shot then h.group, h.group_shot = "", r.shot end   -- a new shot opens on its first group
  h.group = h.group or ""
  h.shot, h.list, h.sel = r.shot, {}, 1
  h.keys = r.keys or "left_right"
  local saves = MS_StorySaves()
  local max = MS_LabelCount() - 1
  local src = {}
  for i = 1, tonumber(r.n) or 0 do
    if type(r[i]) == "table" and (r[i].group or "") == h.group and #src < max then src[#src + 1] = i end
  end
  h.n = #src
  for j, si in ipairs(src) do
    local i, e = j, r[si]
    local pick, ok = nil, false
    for _, a in ipairs(type(e.actions) == "table" and e.actions or {}) do
      if MS_ActionAvailable(a, saves, e) then pick, ok = a, true break end
    end
    pick = pick or (type(e.actions) == "table" and e.actions[1]) or ""
    h.list[i] = { name = e.name, action = pick, available = ok, text = MS_TextOf(e.text, pick), push_shot = e.push_shot,
      ms = tonumber(e.ms) or 800, flood_ms = tonumber(e.flood_ms) or 0, width = nil,
      door = type(e.door) == "string" and e.door or "", door_id = tonumber(e.door_id) or 0,
      door_ms = tonumber(e.door_ms) or 0, door_reverse = e.door_reverse == 1, leave_white = e.leave_white == 1,
      pick_layer = tonumber(e.pick_layer) or 0, pick_index = tonumber(e.pick_index) or 0, draw = e.draw ~= 0,
      pick_option = tonumber(e.pick_option) or -1, open_group = e.open_group or "", back_to = e.back_to or "", src = si,
      outline_tag = tonumber(e.outline_tag) or 0, edge_actor = tonumber(e.edge_actor) or 0, call = e.call or "",
      tile = VRFW.ids.unsigned_or(e.tile, 0), x = 0, y = 0, seen = false }
    if pick == "tile" and (e.text or "") == "" then h.list[i].text = MS_TileName(h.list[i].tile) end
    if e.start == 1 then h.sel = i end
    MS_Log("hotspot", i, e.name, "->", pick, ok and "available" or "not available", h.list[i].text)
    if h.list[i].door_id ~= 0 then
      local registered, kind = VRFW.host.command(MS.DOOR_TYPE, h.list[i].door_id)
      MS_Log("hotspot", e.name, "door", h.list[i].door, string.format("0x%08X", h.list[i].door_id), "registered:",
        tostring(registered) or "call failed", kind and string.format("type 0x%08X", VRFW.ids.unsigned_or(kind, 0)) or "")
    end
  end
  if #src >= max and h.n < (tonumber(r.n) or 0) then MS_Log("vrfw_ms_label has", MS_LabelCount(), "instance(s): only", h.n, "hotspot(s) drawn") end
  h.sel = MS_HotOfFocus(h) or h.sel
end

-- the text's width at scale 1 (the game's measure, else 13 px per character)
local function MS_TextWidth(k, text)
  if scene.label_sent then scene.label_sent[k] = nil end   -- it writes the label: the next MS_Text sends it whole
  VRFW.host.menu_command(MS.NODE_SCALE, MS.LABEL, k, MS.LABEL_NODE, 1600, 76)
  VRFW.host.menu_command(MS.SCALE, MS.LABEL, 1, 1, 1, k)
  VRFW.host.menu_command(MS.TEXT, MS.LABEL, MS.LABEL_NODE, text, k)
  local w = VRFW.host.menu_command(MS.TEXT_SIZE, MS.LABEL, k, MS.LABEL_NODE)
  if type(w) ~= "number" or w <= 0 then w = 13 * #text end
  return w
end

local function MS_HotFrame()
  local h = scene.hot
  local layer = MS_Selected()
  if scene.home then
    h.active, h.shot = false, nil   -- the home entry: no hotspots (A does nothing there)
    return MS_HotHide()
  end
  local r = VRFW.host.command(MS.HOTSPOTS, scene.key)
  if type(r) ~= "table" or r.settled ~= 1 or MS_LabelCount() < 2 then
    h.active = false
    if type(r) ~= "table" then h.shot = nil end
    return MS_HotHide()
  end
  if r.shot ~= h.shot then MS_HotLoad(r) end
  h.sel = MS_HotOfFocus(h) or h.sel   -- a tile hotspot follows the mode row's focus (previous / next mode keys too)
  h.active = h.n > 0 and layer == MS.UPPER
  local outline, hidden = nil, nil
  h.outline_on = nil
  local edge = 0
  for i = 1, h.n do
    local d = h.list[i]
    local e = r[d.src or i]
    d.x, d.y, d.seen = e.x, e.y, e.seen == 1
    if e.seen ~= 1 or not d.draw then
      MS_Text(i, "")                 -- not seen, or drawn by the mod (draw = false)
    else
      d.width = d.width or MS_TextWidth(i, d.text)
      local sc = math.max(0.5, math.min(1.0, e.w * 0.9 / d.width, e.h * 0.8 / 40))
      local sy = sc
      if e.w > 0 and e.h < e.w * 0.45 then sy = sc * math.max(0.6, e.h / (e.w * 0.45)) end
      -- the selected one (only while the mode row has the focus): full white, a little larger, outlined; not available: faint
      local selected = h.active and i == h.sel
      local alpha = not d.available and 0.4 or (selected and 1 or MS.UNSELECTED_ALPHA)
      local grow = selected and MS.SELECTED_GROW or 1
      MS_Text(i, d.text, e.x - d.width * sc * grow / 2, e.y, sc * grow, sy * grow, alpha)
      if selected then
        if d.edge_actor ~= 0 then
          edge = d.edge_actor            -- the actor's own edge, no rectangle
        elseif d.outline_tag ~= 0 then
          h.outline_on = d.outline_tag   -- the mod's outline of the object (map tag), no rectangle
        else
          outline, hidden = e.outline, e.hidden
        end
      end
    end
  end
  if outline then MS_FrameDraw(outline, hidden) else MS_FrameHide() end
  MS_EdgeTo(edge)
  h.drawn = true
end

--- Advanced: Reads the hotspot state; answers shot, selected index, selected name, count ("", 0, "", 0 when none).
function VRFW.menu_scene.hotspot()
  local h = scene.hot
  if not h or not h.shot or (h.n or 0) == 0 then return "", 0, "", 0 end
  local d = h.list[h.sel]
  return h.shot, h.active and h.sel or 0, d and d.name or "", h.n
end

local function MS_ScreenHide()
  for name, st in pairs(scene.screens or {}) do
    if st.shown then
      for _, layer in ipairs(st.layers or {}) do VRFW.host.menu_command(MS.VISIBLE, layer, 0, false) end
      st.shown, st.alpha, st.sent = false, 0, nil
      MS_Log("screen", name, "hidden")
    end
  end
end

local function MS_TagFrame(all)
  local want, order = {}, {}
  for _, t in ipairs(scene.tags or {}) do
    if want[t[1]] == nil then order[#order + 1] = t[1] end
    want[t[1]] = t[2]
  end
  local r = VRFW.host.command(MS.SHOT_TAGS, scene.key)
  local shot = type(r) == "table" and r.shot or ""
  if type(r) == "table" then
    for _, pair in ipairs({ { r.on, true }, { r.off, false } }) do
      for _, id in ipairs(type(pair[1]) == "table" and pair[1] or {}) do
        if want[id] == nil then order[#order + 1] = id end
        want[id] = pair[2]
      end
    end
  end
  -- The hotspots' outline tags: only the selected hotspot's is on.
  local selected = scene.hot and scene.hot.outline_on
  for _, id in ipairs(scene.outline_tags or {}) do
    if want[id] == nil then order[#order + 1] = id end
    want[id] = id == selected
  end
  scene.tag_state = scene.tag_state or {}
  for _, id in ipairs(order) do
    if all or scene.tag_state[id] ~= want[id] then
      local ok = VRFW.host.try_command(MS.MAP_TAG, id, want[id])
      if scene.tag_state[id] ~= want[id] then
        MS_Log(string.format("map tag 0x%08X %s for shot %s (%s)", VRFW.ids.unsigned_or(id, 0), want[id] and "on" or "off", shot, tostring(ok)))
      end
      scene.tag_state[id] = want[id]
    end
  end
end

local function MS_ScreenFrame()
  local r = VRFW.host.command(MS.SCREENS, scene.key)
  if type(r) ~= "table" then return MS_ScreenHide() end
  scene.screens = scene.screens or {}
  for i = 1, tonumber(r.n) or 0 do
    local e = r[i]
    local st = scene.screens[e.name]
    if not st then
      st = { alpha = 0, open = {}, shown = false, layers = e.layers }
      scene.screens[e.name] = st
    end
    local fade = tonumber(e.fade_ms) or 0
    local step = fade > 0 and (1000 / 60) / fade or 1
    local target = (e.on == 1 and e.seen == 1) and 1 or 0
    if st.alpha < target then st.alpha = math.min(target, st.alpha + step)
    elseif st.alpha > target then st.alpha = math.max(target, st.alpha - step) end
    local d = type(e.design) == "table" and e.design or { 0, 0, 1920, 1080 }
    if st.alpha > 0 and e.seen == 1 and d[3] > 0 and d[4] > 0 then
      local sx, sy = (e.x1 - e.x0) / d[3], (e.y1 - e.y0) / d[4]
      for _, layer in ipairs(e.layers) do
        if not st.open[layer] then
          st.open[layer] = true
          VRFW.host.menu_command(MS.OPEN_LAYER, layer, 0)
        end
        -- a still screen sends nothing (st.sent[layer]: the last place and alpha sent, forgotten when hidden)
        st.sent = st.sent or {}
        local px, py, sent = e.x0 - d[1] * sx, -(e.y0 - d[2] * sy), st.sent[layer]
        if sent == nil or sent[1] ~= sx or sent[2] ~= sy or sent[3] ~= px or sent[4] ~= py then
          VRFW.host.menu_command(MS.SCALE, layer, sx, sy, 1, 0)
          VRFW.host.menu_command(MS.POS, layer, px, py, 0, 0)
        end
        if sent == nil or sent[5] ~= st.alpha then
          VRFW.host.menu_command(MS.LAYER_ALPHA, layer, 0, 0, st.alpha)
        end
        if sent == nil then VRFW.host.menu_command(MS.VISIBLE, layer, 0, true) end
        st.sent[layer] = { sx, sy, px, py, st.alpha }
      end
      if not st.shown then
        st.shown = true
        MS_Log(string.format("screen %s shown: %d layer(s) on x %.0f .. %.0f, y %.0f .. %.0f (scale %.3f x %.3f)", e.name,
          #e.layers, e.x0, e.x1, e.y0, e.y1, sx, sy))
      end
    elseif st.shown then
      for _, layer in ipairs(e.layers) do VRFW.host.menu_command(MS.VISIBLE, layer, 0, false) end
      st.shown, st.sent = false, nil
      MS_Log("screen", e.name, "hidden")
    end
  end
end

local function MS_FloodFrame()
  local f = scene.flood
  if not f or MS_FrameCount() <= MS.FLOOD_INSTANCE then return end
  local elapsed = scene.up_frames - f.start
  local begin = f.total - f.length
  if elapsed < begin then return end
  local k = f.length > 0 and math.min(1, (elapsed - begin) / f.length) or 1
  k = k * k * (3 - 2 * k)
  local cx, cy, w, h = 960, 540, 0, 0
  local r = VRFW.host.command(MS.HOTSPOTS, scene.key, f.shot)
  local e = type(r) == "table" and r[f.index] or nil
  if type(e) == "table" and e.seen == 1 then cx, cy, w, h = e.x, e.y, e.w, e.h end
  -- from the rectangle to a little more than the screen
  local fx, fy, fw, fh = cx + (960 - cx) * k, cy + (540 - cy) * k, w + (2000 - w) * k, h + (1140 - h) * k
  local q = MS.FLOOD_INSTANCE
  if not VRFW.paint.shown(MS.FRAME, q) then
    VRFW.host.menu_command(MS.SPRITE, MS.FRAME, MS.FRAME_ATLAS, MS.FRAME_SQUARE, MS.FRAME_SPRITE_NODE, 0, q)
  end
  VRFW.screen_kit.tint(MS.FRAME, q, MS.FLOOD_COLOUR[1], MS.FLOOD_COLOUR[2], MS.FLOOD_COLOUR[3])
  VRFW.host.menu_command(MS.ROTATE, MS.FRAME, 0, 0, 0, q)
  VRFW.host.menu_command(MS.SCALE, MS.FRAME, math.max(fw, 1) / MS.FRAME_QUAD, math.max(fh, 1) / MS.FRAME_QUAD, 1, q)
  VRFW.host.menu_command(MS.POS, MS.FRAME, fx, -fy, 0, q)
  VRFW.paint.show(MS.FRAME, q, true)
  if not f.logged then
    f.logged = true
    MS_Log("light flood from hotspot", f.index, "over", math.floor(f.length * 1000 / 60), "ms")
  end
end

local function MS_DoorFrame()
  local d = scene.door
  if not d or d.done or scene.up_frames - d.start < d.wait then return end
  d.done = true
  local registered, kind = VRFW.host.command(MS.DOOR_TYPE, d.id)
  if registered ~= true then
    MS_Log("door", d.name, string.format("0x%08X", d.id), "not opened: not a registered door of the map (",
      tostring(registered) or "call failed", "): the light flood alone")
    return
  end
  local res = VRFW.host.command(MS.DOOR_OPEN, d.id, true, d.reverse)
  MS_Log("door", d.name, string.format("0x%08X", d.id), "opens", d.reverse and "(reverse clips)" or "", "type",
    kind and string.format("0x%08X", VRFW.ids.unsigned_or(kind, 0)) or "?", tostring(res) or "call failed")
end

-- left / right on the mode row while hotspots are shown: the selection moves, the row's own move is undone
local function MS_HotMove(old, new)
  local h = scene.hot
  local n = type(GetItemButtonNum) == "function" and GetItemButtonNum(true) or 0
  local d = (n > 0) and ((new - old) % n) or (new - old)
  local dir = d == 1 and 1 or -1
  h.sel = ((h.sel - 1 + dir) % h.n) + 1
  h.restore = old
  VRFW.host.command(MS.SOUND, MS.SOUND_MOVE)
  MS_Log("hotspot", h.sel, h.list[h.sel] and h.list[h.sel].name)
end

-- the hotspot nearest the selected one on screen toward (dx, dy) (screen axes: +x right, +y down), nil = none that way
local function MS_HotToward(h, dx, dy)
  local from = h.list[h.sel]
  if not from or not from.seen then return nil end
  local len = math.sqrt(dx * dx + dy * dy)
  local ux, uy = dx / len, dy / len
  local min_cos = math.cos(math.rad(MS.DIRECTION_CONE))
  local best, best_score = nil, math.huge
  for i = 1, h.n do
    local d = h.list[i]
    if i ~= h.sel and d.seen then
      local vx, vy = d.x - from.x, d.y - from.y
      local dist = math.sqrt(vx * vx + vy * vy)
      local cos = dist > 0 and (vx * ux + vy * uy) / dist or -1
      if cos >= min_cos then
        local score = dist * (1 + MS.DIRECTION_ANGLE_WEIGHT * (1 - cos))
        if score < best_score then best, best_score = i, score end
      end
    end
  end
  return best
end

-- a direction key over hotspots with hotspot_keys = "direction": (dx, dy) of the key, the perpendicular key held makes it
-- a diagonal; true = moved (a tile hotspot's tile takes the mode row's focus)
function MS_HotDirection(dx, dy)
  local h = scene.hot
  if dx == 0 then
    if VRFW.host.menu_command(MS.KEY_HELD, MS.KEY_LEFT) then dx = -1 elseif VRFW.host.menu_command(MS.KEY_HELD, MS.KEY_RIGHT) then dx = 1 end
  else
    if VRFW.host.menu_command(MS.KEY_HELD, MS.KEY_UP) then dy = -1 elseif VRFW.host.menu_command(MS.KEY_HELD, MS.KEY_DOWN) then dy = 1 end
  end
  local to = MS_HotToward(h, dx, dy)
  if not to then return false end
  h.sel = to
  local tile = h.list[to].tile
  local idx = tile ~= 0 and MS_TileIndex(tile) or nil
  if idx then
    scene.own_move = scene.up_frames
    scene.focus_wait = { idx = idx, last = scene.up_frames + MS.FOCUS_WAIT_FRAMES }
    VRFW.host.menu_command(MS.FOCUS_MARK, MS.UPPER, idx, true)
    MS_ModeFocused(idx)
  end
  VRFW.host.command(MS.SOUND, MS.SOUND_MOVE)
  MS_Log("hotspot", to, h.list[to].name, string.format("(direction %d, %d)", dx, dy), idx and ("tile index " .. idx) or "")
  return true
end

-- A on the mode row while hotspots are shown: true = handled (the title's press then runs or not as returned)
local function MS_HotEnter()
  local h = scene.hot
  local e = h.list[h.sel]
  if not e then return false end
  if not e.available then
    VRFW.host.command(MS.SOUND, MS.BUZZER)
    MS_Log("hotspot", e.name, ":", e.action, "not available")
    return true, false
  end
  if e.action == "call" then
    -- a function of the title's Lua (a mod's: it does the rest; the title is not left)
    local fn = _G
    for part in tostring(e.call):gmatch("[^%.]+") do fn = type(fn) == "table" and fn[part] or nil end
    if type(fn) ~= "function" then
      MS_Log("hotspot", e.name, ": call", e.call, "is not a function of the title")
      return true, false
    end
    local ok, why = pcall(fn, e.name)
    MS_Log("hotspot", e.name, ": call", e.call, ok and "" or ("error " .. tostring(why)))
    return true, false
  end
  if e.action == "tile" then
    -- the mode row's focus is on this hotspot's tile: the title's own press of it runs
    MS_Log("hotspot", e.name, ": the press of tile", string.format("%.0f", e.tile))
    return true, true
  end
  if e.action == "open_group" then
    -- the shot shows the hotspots of the group (Back: its first group again)
    h.group, h.shot = e.open_group, nil
    VRFW.host.command(MS.SOUND, MS.SOUND_MOVE)
    MS_Log("hotspot", e.name, ": group", e.open_group)
    return true, false
  end
  for _, k in ipairs({ MS.STORY_GO, MS.STORY_KIND, MS.STORY_PICK, MS.STORY_WAIT, MS.CHRONICLE_WAIT, MS.LEAVE_WHITE,
      MS.PICK_LAYER, MS.PICK_INDEX, MS.PICK_WAIT, MS.PICK_OPTION, MS.PICK_RETURN }) do
    MS_Clear(k)
  end
  if e.leave_white then
    VRFW.param.set(MS.LEAVE_WHITE, 1)
  end
  -- Back from what the action opens comes to the title: it opens again on this mode
  if e.back_to == "title" and scene.mode_idx ~= nil then VRFW.host.command(MS.COME_BACK, scene.key, scene.mode_idx) end
  if e.action == "chronicle_map" then
    VRFW.param.set(MS.CHRONICLE_WAIT, e.ms)
    MS_TellTitle()
  elseif e.action == "menu_pick" then
    -- the press is the tile's own; title_main ends after the push-in, the next menu holding pick_layer presses the entry
    VRFW.param.set(MS.PICK_LAYER, e.pick_layer)
    VRFW.param.set(MS.PICK_INDEX, e.pick_index + 1)
    if (e.pick_option or -1) >= 0 then VRFW.param.set(MS.PICK_OPTION, e.pick_option + 1) end
    if e.back_to == "title" then VRFW.param.set(MS.PICK_RETURN, 1) end
    VRFW.param.set(MS.PICK_WAIT, e.ms)
    MS_TellTitle()
  elseif e.action == "story_continue" or e.action == "story_new_game" then
    VRFW.param.set(MS.STORY_GO, e.ms)
    VRFW.param.set(MS.STORY_KIND, e.action == "story_new_game" and 2 or 1)
  else
    VRFW.param.set(MS.STORY_PICK, STORY_ROW[e.action] + 1)
    VRFW.param.set(MS.STORY_WAIT, e.ms)
  end
  if type(e.push_shot) == "string" and e.push_shot ~= "" then
    VRFW.host.command(MS.SHOT, scene.key, e.push_shot)
  end
  if e.flood_ms > 0 then
    scene.flood = { shot = h.shot, index = e.src or h.sel, start = scene.up_frames, total = e.ms * 60 / 1000,
      length = math.min(e.flood_ms, e.ms) * 60 / 1000, logged = false }
  end
  if e.door_id ~= 0 then
    scene.door = { id = e.door_id, name = e.door, start = scene.up_frames, wait = e.door_ms * 60 / 1000, reverse = e.door_reverse,
      done = false }
  end
  MS_Log("hotspot", e.name, ":", e.action, "after", e.ms, "ms (push", tostring(e.push_shot), ", light", e.flood_ms, "ms, door",
    e.door_id ~= 0 and (e.door .. " after " .. e.door_ms .. " ms") or "none", ", leave", e.leave_white and "white" or "black", ")")
  return true, true
end

--- Internal: gate of the scene reveal for key; answers true unless another module overrides it.
if VRFW.menu_scene.can_reveal == nil then
  function VRFW.menu_scene.can_reveal(key) return true end
end

local function MS_GoUp(key)
  if VRFW.menu_scene.can_reveal(key) ~= true then return false end
  local ok = VRFW.host.command(MS.SET, "up")
  if ok ~= 1 then
    return false
  end
  scene.key, scene.phase, scene.up_frames = key, "up", 0
  VRFW.host.command(MS.FADE, 0, 0.3)
  VRFW.host.command(MS.FADE, 0, 0.3, 1)
  local sc = VRFW.host.command(MS.SCENE, key)
  scene.hide = type(sc) == "table" and type(sc.hide_layers) == "table" and sc.hide_layers or {}
  scene.close = type(sc) == "table" and type(sc.close_menus) == "table" and sc.close_menus or {}
  scene.hidden_set = {}
  for _, id in ipairs(scene.hide) do scene.hidden_set[id] = true end
  scene.modes = type(sc) == "table" and sc.shots_select_modes == 1
  scene.walk = type(sc) == "table" and sc.walk == 1
  scene.label_on = not (type(sc) == "table" and sc.mode_label == 0)
  scene.label_x = type(sc) == "table" and tonumber(sc.mode_label_x) or 64
  scene.label_y = type(sc) == "table" and tonumber(sc.mode_label_y) or 880
  scene.label_scale = type(sc) == "table" and tonumber(sc.mode_label_scale) or 0.75
  MS_HideOwn()
  scene.mode_idx, scene.label, scene.cursor_hidden, scene.label_count = nil, nil, false, nil
  scene.frame_count, scene.frame_shown, scene.flood, scene.door = nil, false, nil, nil
  scene.hot = { n = 0, list = {}, sel = 1 }
  scene.screens = {}
  MS_Clear(MS.LEAVE_WHITE)
  for _, k in ipairs({ MS.PICK_LAYER, MS.PICK_INDEX, MS.PICK_WAIT }) do MS_Clear(k) end
  scene.actions = {}
  for _, a in ipairs(type(sc) == "table" and type(sc.actions) == "table" and sc.actions or {}) do
    if type(a) == "table" and type(a.tile) == "number" then scene.actions[VRFW.ids.unsigned_or(a.tile, 0)] = a end
  end
  MS_Log("opened over the map of", key, "(scene up):", #scene.hide, "layer(s) to hide,", #scene.close, "field menu(s) to close,",
    scene.modes and "the shots select the modes" or "the mode row as the game's")
  local okp, x, y, z = VRFW.host.command(MS.CAMERA_POS)
  MS_Log("field camera anchor (the walker):", tostring(okp), tostring(x), tostring(y), tostring(z))
  MS_CloseField()
  MS_Hide()
  scene.tags, scene.tag_state = {}, {}
  scene.outline_tags = type(sc) == "table" and type(sc.outline_tags) == "table" and sc.outline_tags or {}
  for _, pair in ipairs({ { type(sc) == "table" and sc.map_tags_on, true }, { type(sc) == "table" and sc.map_tags_off, false } }) do
    for _, tag in ipairs(type(pair[1]) == "table" and pair[1] or {}) do
      scene.tags[#scene.tags + 1] = { tag, pair[2] }
      scene.tag_state = scene.tag_state or {}
      scene.tag_state[tag] = pair[2]
      local okt = VRFW.host.try_command(MS.MAP_TAG, tag, pair[2])
      MS_Log(string.format("map tag 0x%08X %s (%s)", VRFW.ids.unsigned_or(tag, 0), pair[2] and "on" or "off", tostring(okt)))
    end
  end
  scene.focus, scene.home, scene.home_restore, scene.home_leave, scene.focus_wait = nil, false, nil, false, nil
  scene.home_shot = scene.modes and type(sc) == "table" and type(sc.home_shot) == "string" and sc.home_shot ~= "" and sc.home_shot or nil
  -- A return to the title after an action that declared it (return = "title") opens on the mode it left from.
  local back = tonumber((VRFW.host.command(MS.COME_BACK, key))) or -1
  if back >= 0 and VRFW.menu_scene.focus_mode(back) then
    MS_Log("opened on mode", back, "(the return of the action it left by)")
  elseif scene.home_shot then
    MS_SetHome(true, "the menu opens on it")
  end
  MS_ReportFocus()               -- the tile focused at the open
  local open_layer, open_idx = MS_Selected()
  if scene.home then
    MS_ModeFocused(-1)
  elseif open_layer == MS.UPPER and type(open_idx) == "number" then
    MS_ModeFocused(open_idx)
  end
  return true
end

local function MS_Ask()
  local state, key = VRFW.host.command(MS.STATE)
  if type(state) ~= "string" then
    scene.asks = scene.asks + 1
    if scene.asks > MS.ASK_FRAMES then
      MS_Log("the framework did not answer: the retail main menu")
      scene.phase = "off"
    end
    return
  end
  if state == "switching" or state == "up" then
    scene.phase = "going_up"
    scene.key = key
    local sc = VRFW.host.command(MS.SCENE, key)
    scene.hide = type(sc) == "table" and type(sc.hide_layers) == "table" and sc.hide_layers or {}
    -- a walkable scene's main menu with walk_menu_fade_seconds = 0 comes over the live field: never held black
    scene.seamless = type(sc) == "table" and sc.walk == 1 and tonumber(sc.walk_menu_fade_seconds) == 0
    MS_Hide()
    return
  end
  if state == "options" and VRFW.host.command(MS.CARRY, MS.CARRY_OUTCOME) == MS.CARRY_TITLE then
    -- the carried game's straight reset into Options fell back to the title (the kept game not loaded back): the
    -- scene's straight way in is cancelled as when the reset is refused, and this title asks for the scene its own way
    VRFW.host.command(MS.TRAVEL, "cancel")
    state, key = VRFW.host.command(MS.STATE)
    MS_Log("the straight reset fell back to the title (the kept game was not loaded back): the scene's run is cancelled, now",
      tostring(state))
  end
  if state ~= "idle" then
    MS_Fail("the main menu opened while the scene was at " .. state)
    return
  end
  MS_HudBack()                 -- no scene up: the field HUD is the game's again
  local k = VRFW.host.command(MS.FOR, MS.MENU)
  if type(k) ~= "string" then
    scene.asks = scene.asks + 1
    if scene.asks > MS.ASK_FRAMES then scene.phase = "off" end
    return
  end
  if k == "" then
    scene.phase = "off"
    return
  end
  if VRFW.host.command(MS.HAS_SAVE, 1) ~= true then
    MS_Log("scene", k, "skipped: no save data (the scene loads the save first)")
    VRFW.host.command(MS.SET, "uncover", "no save data")
    scene.phase = "off"
    return
  end
  local sc = VRFW.host.command(MS.SCENE, k)
  scene.timeout = type(sc) == "table" and tonumber(sc.timeout_ms) and math.floor(sc.timeout_ms / 1000 * 60) or 600
  -- a walkable scene never shows this menu on its way in: its request need not wait for the menu's opening
  scene.walk_entry = type(sc) == "table" and sc.walk == 1
  scene.key, scene.phase, scene.frames = k, "wait_ready", 0
  VRFW.host.command(MS.FADE, 1, 0)
  MS_Log("scene", k, "declared for this menu: black, waiting for the menu to be ready")
end

-- A walkable scene's main menu walks on where the walker stands, without the reset (title_main ends the title, the
-- field state comes back over the map it kept); refused, the reset walks again at the kept place. `why` names the
-- press (Back, the scene's main menu entry). Answers true when one of the two went.
local function MS_WalkOn(why)
  local okr, whyr = VRFW.host.command(MS.RESUME, scene.key)
  if okr == 1 then
    VRFW.param.set(MS.RESUME_PARAM, 1)
    MS_TellTitle()
    scene.phase = "off"
    MS_Log(why, "on the walkable scene's main menu: walking on (no reset)")
    return true
  end
  MS_Log(why, "without the reset refused (", tostring(whyr), "): the reset walks again")
  local ok, whyw = VRFW.host.command(MS.REWALK, scene.key)
  if ok == 1 then
    VRFW.host.command(MS.FADE, 1, 0.3)
    scene.phase = "off"
    MS_Log(why, "on the walkable scene's main menu: walking again")
    return true
  end
  MS_Log(why, "on the walkable scene's main menu refused (", tostring(whyw), "): the title's own way")
  return false
end

--- Internal: A main menu entry of walkable scene `key` (CMND_VRFW_MENU_SCENE_WALK answered 3, the title row): over that
--- scene the menu walks on as Back does ("walk_on"); with no scene on this menu it asks its own title for the scene
--- now, with no reset ("ask": the framework made the scene this menu's); nil when this menu cannot go on (the caller
--- resets).
function VRFW.menu_scene.enter(key)
  if scene.phase == "up" and scene.walk and scene.key == key then
    return MS_WalkOn("the scene's entry") and "walk_on" or nil
  end
  if scene.phase ~= "off" then return nil end
  scene.phase, scene.frames, scene.asks = "ask", 0, 0
  MS_Log("scene", key, "asked by its main menu entry: this title asks for it (no reset)")
  return "ask"
end

--- Internal: Tells whether this menu is on a scene's way in (asking, waiting for the menu, the request sent or taken).
function VRFW.menu_scene.entering()
  return scene.phase == "ask" or scene.phase == "wait_ready" or scene.phase == "requested" or scene.phase == "handed"
end

local function MS_Step()
  if scene.phase == "off" then
    return
  end
  scene.frames = scene.frames + 1
  if scene.phase == "ask" then
    MS_Ask()
  elseif scene.phase == "wait_ready" then
    VRFW.host.command(MS.FADE, 1, 0)
    -- A walkable scene's way in is black and never shows this menu: its request goes as soon as title_main reads the
    -- menu's requests (TITLE_READY) with no window over the menu, without waiting for the menu's opening to end (about
    -- 0.7 s in the owner's log of 2026-11-21).
    local early = scene.walk_entry and VRFW.param.has(MS.TITLE_READY)
      and VRFW.host.command(MS.MSG_BUSY) ~= true and VRFW.host.command(MS.IS_MENU, MS.SHEET) ~= true
    if early or MS_Ready() then
      local ok = VRFW.host.command(MS.SET, "requested", scene.key)
      if ok == 1 then
        VRFW.host.command(MS.FADE, 1, 0)
        VRFW.param.set(MS.GO, 1)
        MS_TellTitle()
        scene.phase, scene.frames = "requested", 0
        MS_Log("black: Options requested from the title (it loads the save, then the map of", scene.key, "loads)",
          early and "before the menu's opening ended" or "with the menu ready")
      elseif ok == 0 then
        MS_Fail("the framework refused the request")
      end
    elseif scene.frames > MS.READY_FRAMES then
      MS_Log("the menu was not ready within", MS.READY_FRAMES, "frames: the retail main menu this time")
      VRFW.host.command(MS.SET, "uncover", "the menu was not ready")
      VRFW.host.command(MS.FADE, 0, 0.3)
      scene.phase = "off"
    end
  elseif scene.phase == "requested" then
    VRFW.host.command(MS.FADE, 1, 0)    -- stay black until the title leaves
    if not VRFW.param.has(MS.GO) then
      scene.phase = "handed"
      MS_Log("title_main took the request after", scene.frames, "frame(s)")
    elseif scene.frames > scene.timeout then
      MS_Fail("title_main did not take the request within " .. scene.timeout .. " frames")
    end
  elseif scene.phase == "going_up" then
    MS_Hide()
    -- Native title/menu opening animations may request their own fade-in.
    if not scene.seamless then VRFW.host.command(MS.FADE, 1, 0) end
    scene.wait_up = (scene.wait_up or 0) + 1
    if (not MS_Ready() or not VRFW.param.has(MS.TITLE_READY)) and scene.wait_up < 300 then
      return
    end
    if scene.wait_up >= 300 then MS_Log("the title did not report ready within 300 frames: up anyway") end
    if not MS_GoUp(scene.key) and scene.wait_up > 300 + MS.ASK_FRAMES then
      MS_Fail("the framework did not confirm the scene up")
    end
  elseif scene.phase == "up" then
    scene.up_frames = scene.up_frames + 1
    if scene.home_restore ~= nil then
      -- a left / right into or out of the home entry: the row's focus to the tile it keeps
      local to, leave = scene.home_restore, scene.home_leave
      scene.home_restore, scene.home_leave = nil, false
      if leave then
        MS_SetHome(false, "left / right")
        scene.focus_wait = { idx = to, last = scene.up_frames + MS.FOCUS_WAIT_FRAMES }
      end
      scene.own_move = scene.up_frames
      VRFW.host.menu_command(MS.FOCUS_MARK, MS.UPPER, to, true)
    end
    MS_ReportFocus()
    if scene.modes then
      MS_Hide(scene.up_frames % 30 == 0)
      if scene.hot.restore ~= nil then
        -- a left / right between hotspots: the row's focus back on its mode
        scene.own_move = scene.up_frames
        VRFW.host.menu_command(MS.FOCUS_MARK, MS.UPPER, scene.hot.restore, true)
        scene.hot.restore = nil
      end
      MS_ModeFrame()
      MS_HotFrame()
      MS_ScreenFrame()
      MS_DoorFrame()
      MS_FloodFrame()
    elseif scene.up_frames % 30 == 0 then
      MS_Hide(true)
    end
    MS_TagFrame(scene.up_frames % 30 == 0)
    if scene.up_frames % 30 == 0 then
      MS_CloseField()
    end
    if scene.up_frames == 60 then
      MS_Log("scene up for", scene.up_frames, "frames (", math.floor(scene.up_frames / 60), "s )")
    end
  end
end

if VRFW.host ~= nil then
  -- The labels and the outline open and close with the title (their layer group rows keep the default flags) and stay
  -- hidden until drawn: an instance opened by hand would sit outside the title's close and hold it.
  VRFW.paint.hidden({MS.LABEL, MS.FRAME})
  VRFW.host.on("title_menu_2", "OnInit", {
    id = MS.ID .. ".init",
    phase = "before",
    fn = function()
      MS_HideOwn()
      scene.phase, scene.frames, scene.asks, scene.key, scene.hide, scene.hidden, scene.up_frames = "ask", 0, 0, nil, {}, {}, 0
      scene.counts, scene.hidden_set, scene.modes, scene.mode_idx, scene.label, scene.cursor_hidden, scene.label_count = {}, {}, false, nil, nil, false, nil
      scene.hot, scene.own_move, scene.screens = { n = 0, list = {}, sel = 1 }, false, {}
      scene.frame_count, scene.frame_shown, scene.flood, scene.door = nil, false, nil, nil
      MS_Clear(MS.STORY_PICK)           -- A submenu pick never outlives the title it came from.
      MS_Clear(MS.CHRONICLE_WAIT)
      VRFW.host.command(MS.PENDING, "")           -- a title opened: no menu after a leave is waiting
      scene.close, scene.closed, scene.seen, scene.wait_up = {}, 0, {}, 0
      MS_Clear(MS.GO)    -- A request never outlives the title it came from.
      MS_Clear(MS.OPTIONS)
      MS_Clear(MS.TITLE_READY)          -- set again by this title's title_main once it reads requests
      scene.home_shot, scene.home, scene.home_restore, scene.home_leave, scene.focus_wait = nil, false, nil, false, nil
    end,
  })
  -- frame-calls: loop left: while the title's menu scene is up, MS_Step asks the scene's hotspots, screens and shot
  -- tags (VRFW_MENU_SCENE_HOTSPOTS / _SCREENS / _SHOT_TAGS), the focus and the cursor each frame and hides again every
  -- 30 frames: the camera drifts, so the labels follow the scene; the labels, the outline and the screens send only
  -- what moved (a still scene sends no layer command); the asks need one framework answer per change of the scene
  VRFW.host.on("title_menu_2", "Step", {
    id = MS.ID .. ".step",
    phase = "after",
    fn = function()
      local ok, err = pcall(MS_Step)
      if not ok then
        MS_Fail("error " .. tostring(err))
      end
    end,
  })
  -- the home entry: A on the hidden row does nothing (no sound, no request)
  VRFW.host.on("title_menu_2", "OnEnter", {
    id = MS.ID .. ".home_enter",
    phase = "before",
    priority = -100,
    fn = function(a1)
      if scene.phase == "up" and scene.home and a1 == MS.UPPER then
        MS_Log("A on the home entry: nothing")
        return VRFW.host.HALT
      end
    end,
  })
  VRFW.host.on("title_menu_2", "OnBack", {
    id = MS.ID .. ".hotspot_group_back",
    phase = "around",
    fn = function(nxt, ...)
      local h = scene.hot
      if scene.phase == "up" and h and (h.group or "") ~= "" then
        MS_Log("hotspot group", h.group, "left (Back)")
        h.group, h.shot = "", nil
        VRFW.host.command(MS.SOUND, MS.SOUND_MOVE)
        return 1
      end
      if scene.phase == "up" and scene.walk and MS_WalkOn("Back") then
        return 1
      end
      return nxt(...)
    end,
  })
  VRFW.host.on("title_menu_2", "OnEnter", {
    id = MS.ID .. ".tile_action",
    phase = "around",
    fn = function(nxt, a1, a2, ...)
      if scene.phase == "up" and a1 == MS.UPPER and scene.hot and scene.hot.active then
        local ok, handled, press = pcall(MS_HotEnter)
        if ok and handled then
          if press then return nxt(a1, a2, ...) end
          return
        end
      end
      if scene.phase == "up" and a1 == MS.UPPER and type(GetTitleMenuItemId) == "function" and scene.actions then
        local ok, item = pcall(GetTitleMenuItemId, a2, true)
        local act = ok and type(item) == "number" and scene.actions[VRFW.ids.unsigned_or(item, 0)] or nil
        MS_Clear(MS.LEAVE_WHITE)
        if act and act.leave_white == 1 then
          VRFW.param.set(MS.LEAVE_WHITE, 1)
        end
        if act and act.action == "chronicle_map" then
          MS_Clear(MS.CHRONICLE_WAIT)
          VRFW.param.set(MS.CHRONICLE_WAIT, tonumber(act.ms) or 800)
          MS_TellTitle()
          if type(act.shot) == "string" and act.shot ~= "" then
            VRFW.host.command(MS.SHOT, scene.key, act.shot)
          end
          MS_Log("tile action chronicle_map: push-in", tostring(act.shot), tonumber(act.ms), "ms, then the Chronicle map")
        elseif act and act.action == "continue_story" then
          local has, saves = VRFW.host.command(MS.STORY_INFO)
          if type(saves) == "number" and saves > 0 then
            MS_Clear(MS.STORY_GO)
            VRFW.param.set(MS.STORY_GO, tonumber(act.ms) or 800)
            if type(act.shot) == "string" and act.shot ~= "" then
              VRFW.host.command(MS.SHOT, scene.key, act.shot)
            end
            MS_Log("tile action continue_story: push-in", tostring(act.shot), tonumber(act.ms), "ms, then the story («Continuar»)")
          else
            MS_Log("tile action continue_story: no story save (", tostring(saves), "): the game's story submenu")
          end
        end
      end
      return nxt(a1, a2, ...)
    end,
  })

  VRFW.host.on("title_menu_2", "OnFunction", {
    id = MS.ID .. ".shot_keys",
    phase = "around",
    fn = function(nxt, a1, a2, ...)
      if a1 == MS.FOCUS_MOVE and scene.phase == "up" and scene.modes then
        local ok, done = pcall(MS_ModeUpDown, a2)
        if ok and done then return end
        return nxt(a1, a2, ...)
      end
      if a1 ~= MS.SHOT_PREV and a1 ~= MS.SHOT_NEXT then
        return nxt(a1, a2, ...)
      end
      if scene.phase == "up" and scene.modes then
        local ok, err = pcall(MS_ModeStep, a1 == MS.SHOT_PREV and -1 or 1)
        if not ok then MS_Log("mode key error:", tostring(err)) end
      elseif scene.phase == "up" then
        local shot = VRFW.host.command(MS.SHOT_STEP, scene.key, a1 == MS.SHOT_PREV and -1 or 1)
        MS_Log("shot key", a1 == MS.SHOT_PREV and "previous" or "next", "-> shot", tostring(shot))
      end
    end,
  })
  VRFW.host.on("title_menu_2", "OnChangeFocus", {
    id = MS.ID .. ".hotspot_keys",
    phase = "around",
    fn = function(nxt, a1, ...)
      -- (a move made here is reported within a few frames; an older mark is stale)
      if scene.own_move and scene.up_frames - scene.own_move <= 5 then
        scene.own_move = false
        local r = table.pack(nxt(a1, ...))
        if scene.phase == "up" and scene.modes then MS_Hide() end
        return table.unpack(r, 1, r.n)
      end
      if scene.phase == "up" and a1 == MS.UPPER and scene.hot and scene.hot.active and scene.hot.n > 1 then
        local new = VRFW.host.menu_command(MS.FOCUS_INDEX, MS.UPPER)
        local _, old = MS_Selected()
        if type(new) == "number" and type(old) == "number" and new ~= old and scene.hot.keys == "direction" then
          local n = type(GetItemButtonNum) == "function" and GetItemButtonNum(true) or 0
          local step = (n > 0) and ((new - old) % n) or (new - old)
          local ok, err = pcall(MS_HotDirection, step == 1 and 1 or -1, 0)
          if not ok then MS_Log("hotspot direction error:", tostring(err)) end
          return
        end
        if type(new) == "number" and type(old) == "number" and new ~= old then
          local ok, err = pcall(MS_HotMove, old, new)
          if ok then return end
          MS_Log("hotspot move error:", tostring(err))
        end
      end
      if scene.phase == "up" and scene.modes and scene.home_shot and a1 == MS.UPPER then
        local new = VRFW.host.menu_command(MS.FOCUS_INDEX, MS.UPPER)
        local layer, old = MS_Selected()
        if layer == MS.UPPER and type(new) == "number" and type(old) == "number" and new ~= old then
          local ok, handled = pcall(MS_HomeMove, old, new)
          if ok and handled then return end
          if not ok then MS_Log("home move error:", tostring(handled)) end
        end
      end
      local r = table.pack(nxt(a1, ...))
      if scene.phase == "up" and scene.modes then MS_Hide() end
      return table.unpack(r, 1, r.n)
    end,
  })
  VRFW.host.on("title_menu_2", "OnOpenLayer", {
    id = MS.ID .. ".layers",
    phase = "after",
    fn = function(r, a1, a2)
      -- the title laid out one of the scene's own layers again: what was sent to it is sent whole next time
      if a1 == MS.LABEL and scene.label_sent then scene.label_sent[a2 or 0] = nil end
      if a1 == MS.FRAME and scene.frame_sent then scene.frame_sent[a2 or 0] = nil end
      for _, st in pairs(scene.screens or {}) do
        if st.sent then st.sent[a1] = nil end
      end
      if scene.phase ~= "up" and scene.phase ~= "going_up" then
        return
      end
      for _, id in ipairs(scene.hide) do
        if a1 == id then
          VRFW.host.menu_command(MS.VISIBLE, a1, a2 or 0, false)
        end
      end
    end,
  })
end
