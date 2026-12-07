-- lua_patch.scope: used

-- The penalty shoot-out scoreboard on the match screen: the layers of Menus/shootout_scoreboard.toml, the art of
-- Images/shootout_scoreboard, the layout of options.toml [config.shootout_scoreboard]. The rule engine publishes the
-- shoot-out as the menu feed VRFW.rule_engine.shootout (docs/framework/menu-event.md «Menu feeds»); the scoreboard is
-- redrawn when the feed brings a change and when its layers open, never asked each frame.
-- Runs only in the match HUD scripts whose layout holds its layers (STEMS: the loader picks the VMs whose script the
-- file names); the menus that only include soccer_constant_menu_inc (enjoy_team_select_menu, soccer_formation_menu)
-- never load it.
-- Layout and art after «I'm Innocent»'s ChronicleHeroicPlus mod.
local STEMS = { ["soccer_constant_menu"] = true, ["soccer_battle_constant_menu"] = true }
local HERE = VRFW.host.script()
if STEMS[HERE] then
  local crc = VRFW.ids.crc32
  local C = {
    CONFIG = crc("CMND_VRFW_CONFIG_GET"),
    LOG = crc("CMND_VRFW_LOG"), IS_OPEN = crc("CMND_IS_OPEN_LAYER"), VISIBLE = crc("CMND_SET_LAYER_VISIBLE"),
    POS = crc("CMND_SET_LAYER_LOCAL_POS"), SCALE = crc("CMND_SET_LAYER_LOCAL_SCALE"), PRIORITY = crc("CMND_SET_DRAW_PRIORITY"),
    SET_TEXT = crc("CMND_SET_MENU_TEXT_STRING"), TEXT_SIZE = crc("CMND_GET_MENU_TEXT_RECT_SIZE"),
    TEXT_STYLE = VRFW.commands.TEXT_STYLE, SPRITE = VRFW.commands.SET_SPRITE,
  }
  local ATLAS = crc("#/menu/00_soccer/basicqol_shootout/basicqol_shootout.g4tx")
  local SPRITE = { panel = "basicqol_shootout_panel", O = "basicqol_shootout_goal", X = "basicqol_shootout_miss",
    next = "basicqol_shootout_current", wait = "basicqol_shootout_wait" }
  -- the cmn01_10 quad: its sprite slot and its side in px at scale 1
  local QUAD = { SLOT = crc("icon_new01"), SIDE = 36 }
  -- the text clone of soccer00_81_approval_command_button: its node, the box's left inset and the style (as the stoppage-time telop)
  local TEXT = { NODE = crc("_text_btn01"), BOX_LEFT = -32, STYLE = crc("fs2_26_w_lc_2d2_001_nr"), STYLE_HEIGHT = 26, CHAR_WIDTH = 0.55 }
  -- text rows: title, the user's name, the rival's name, the user's goals, the rival's goals
  local TEXT_ROWS = 5
  -- icon layers: two rows of CELLS_PER_ROW (the menu's layer count)
  local CELLS_PER_ROW = 8
  local CELL_LAYERS = 2 * CELLS_PER_ROW
  local KEYS = { title = "tie_break_penalties", user = "shootout_user", rival = "shootout_rival" }
  local CONFIG_KEYS = { "panel_x", "panel_y", "panel_width", "panel_height", "title_y", "title_height", "row_y", "row_gap",
    "name_x", "score_x", "text_height", "cell_x", "cell_gap", "cell_size", "cells", "priority_panel", "priority_cells", "priority_text" }

  local L = { panel = crc("basicqol_shootout_panel"), text = {}, cell = {} }
  for i = 0, TEXT_ROWS - 1 do L.text[i] = crc("basicqol_shootout_text_" .. i) end
  for i = 0, CELL_LAYERS - 1 do L.cell[i] = crc("basicqol_shootout_cell_" .. i) end
  local OWN = { [L.panel] = true }
  for _, layer in pairs(L.text) do OWN[layer] = true end
  for _, layer in pairs(L.cell) do OWN[layer] = true end

  local FEED = "VRFW.feed:VRFW.rule_engine.shootout"
  -- shoot: the shoot-out the feed last brought (nil: no scoreboard)
  local S = { config = nil, drawn = nil, shoot = nil }

  local function menu(cmd, ...)
    return VRFW.host.menu_command(cmd, ...)
  end

  -- options.toml [config.shootout_scoreboard] (read once); false when a value is missing.
  local function scoreboard_layout()
    if S.config == nil then
      local c = {}
      for _, key in ipairs(CONFIG_KEYS) do
        local v = VRFW.host.command(C.CONFIG, "BasicQOL", "shootout_scoreboard." .. key)
        if type(v) ~= "number" then
          VRFW.host.command(C.LOG, "BasicQOL shootout_scoreboard", "options.toml [config.shootout_scoreboard] has no number " .. key .. ": no scoreboard")
          S.config = false
          return false
        end
        c[key] = v
      end
      c.cells = math.max(1, math.min(math.floor(c.cells), CELLS_PER_ROW))
      S.config = c
    end
    return S.config
  end

  -- The mod.toml [text] row `key` (served as BasicQOL.<key>).
  local function text_of(key)
    return VRFW.host.text("BasicQOL." .. key)
  end

  local function quad(layer, sprite, x, y, w, h, priority)
    if sprite == nil then
      menu(C.VISIBLE, layer, 0, false)
      return
    end
    menu(C.VISIBLE, layer, 0, true)
    menu(C.PRIORITY, layer, 0, priority, true)
    menu(C.SPRITE, layer, ATLAS, crc(sprite), QUAD.SLOT, 0, 0)
    menu(C.SCALE, layer, w / QUAD.SIDE, h / QUAD.SIDE, 1, 0)
    menu(C.POS, layer, x, -y, 0, 0)
  end

  -- Text `text` on layer `layer`: its left edge at `left`, or centred on `centre`; its middle line at `y`.
  local function label(layer, text, height, y, priority, left, centre)
    if text == nil or text == "" then
      menu(C.VISIBLE, layer, 0, false)
      return
    end
    local scale = height / TEXT.STYLE_HEIGHT
    menu(C.VISIBLE, layer, 0, true)
    menu(C.PRIORITY, layer, 0, priority, true)
    menu(C.TEXT_STYLE, layer, 0, TEXT.NODE, TEXT.STYLE)
    menu(C.SCALE, layer, 1, 1, 1, 0)
    local width = menu(C.TEXT_SIZE, layer, 0, TEXT.NODE, text)
    if type(width) ~= "number" or width <= 1 or width > 4000 then width = #text * TEXT.CHAR_WIDTH * TEXT.STYLE_HEIGHT end
    local x = left or (centre - width * scale / 2)
    menu(C.SET_TEXT, layer, TEXT.NODE, text, 0)
    menu(C.SCALE, layer, scale, scale, 1, 0)
    menu(C.POS, layer, x - TEXT.BOX_LEFT * scale, -y, 0, 0)
  end

  -- The shoot-out of the feed's numbers (kicks, next side, user goals, rival goals, user kicks taken, rival kicks taken,
  -- then each kick 1 scored / 0 missed, the user's first), or nil when no scoreboard is shown.
  local function shootout(...)
    local n = select("#", ...)
    if n < 6 then return nil end
    local v = { ... }
    local taken = { math.floor(v[5]), math.floor(v[6]) }
    local marks, at = {}, 7
    for side = 1, 2 do
      local row = {}
      for i = 1, taken[side] do
        row[i] = v[at] == 1 and "O" or "X"
        at = at + 1
      end
      marks[side] = table.concat(row)
    end
    return { kicks = math.floor(v[1]), next = math.floor(v[2]), goals = { math.floor(v[3]), math.floor(v[4]) }, marks = marks }
  end

  local function key_of(s)
    if s == nil then return "" end
    return table.concat({ s.kicks, s.marks[1], s.marks[2], s.goals[1], s.goals[2], s.next }, "|")
  end

  local function hide_all()
    menu(C.VISIBLE, L.panel, 0, false)
    for _, layer in pairs(L.text) do menu(C.VISIBLE, layer, 0, false) end
    for _, layer in pairs(L.cell) do menu(C.VISIBLE, layer, 0, false) end
  end

  -- The icon of kick `i` of side `side` (1 user, 2 rival), nil past the kicks shown.
  local function cell_sprite(s, side, i, count)
    if i > count then return nil end
    local mark = s.marks[side]:sub(i, i)
    if mark == "O" or mark == "X" then return SPRITE[mark] end
    if s.next == side and i == #s.marks[side] + 1 then return SPRITE.next end
    return SPRITE.wait
  end

  local function draw(s)
    local c = scoreboard_layout()
    if not c or s == nil then
      hide_all()
      return
    end
    quad(L.panel, SPRITE.panel, c.panel_x, c.panel_y, c.panel_width, c.panel_height, c.priority_panel)
    label(L.text[0], text_of(KEYS.title), c.title_height, c.title_y, c.priority_text, nil, c.panel_x)
    for side = 1, 2 do
      local y = c.row_y + (side - 1) * c.row_gap
      label(L.text[side], text_of(side == 1 and KEYS.user or KEYS.rival), c.text_height, y, c.priority_text, c.name_x, nil)
      label(L.text[side + 2], tostring(s.goals[side]), c.text_height, y, c.priority_text, nil, c.score_x)
    end
    -- the kicks to show: the planned ones, every kick taken and the next one; the last `cells` of them
    local count = math.max(s.kicks, #s.marks[1], #s.marks[2])
    if s.next == 1 or s.next == 2 then count = math.max(count, #s.marks[s.next] + 1) end
    local first = math.max(1, count - c.cells + 1)
    for side = 1, 2 do
      for col = 0, c.cells - 1 do
        local layer = L.cell[(side - 1) * (CELLS_PER_ROW) + col]
        local x, y = c.cell_x + col * c.cell_gap, c.row_y + (side - 1) * c.row_gap
        quad(layer, cell_sprite(s, side, first + col, count), x, y, c.cell_size, c.cell_size, c.priority_cells)
      end
      for col = c.cells, CELLS_PER_ROW - 1 do menu(C.VISIBLE, L.cell[(side - 1) * (CELLS_PER_ROW) + col], 0, false) end
    end
  end

  local function refresh(force)
    if menu(C.IS_OPEN, L.panel, 0) ~= true then return end
    local s = S.shoot
    local key = key_of(s)
    if not force and key == S.drawn then return end
    S.drawn = key
    draw(s)
  end

  VRFW.host.wrap("OnOpenSoccerConstantMenuLayer", function(game_open_layer)
    return function(layer, index, ...)
      local r = table.pack(game_open_layer(layer, index, ...))
      if OWN[layer] then
        -- a layer opens with its clone's look: hidden until the scoreboard draws it
        pcall(menu, C.VISIBLE, layer, 0, false)
        S.drawn = nil
        pcall(refresh, true)
      end
      return table.unpack(r, 1, r.n)
    end
  end, { id = "BasicQOL.shootout_scoreboard_open" })

  local function heard(...)
    S.shoot = shootout(...)
    pcall(refresh, false)
  end

  -- Subscribes at the script's OnInit: the engine registers funcLuaCommand only after the menu chunk ran.
  local function listen()
    local events = VRFW.menu_event
    local ok, why = false, nil
    if events ~= nil then
      ok, why = events.on(FEED, 0, "BasicQOL.shootout_scoreboard@" .. tostring(S):gsub("^table: ", ""), heard)
    end
    if not ok and why ~= (events ~= nil and events.LATER or nil) then
      VRFW.host.command(C.LOG, "BasicQOL shootout_scoreboard", "no menu feed reaches this menu (" .. tostring(why) .. "): no scoreboard")
    end
  end

  VRFW.host.wrap_once("OnInit", "BasicQOL.shootout_scoreboard", function(game_init, ...)
    local r = table.pack(game_init(...))
    listen()
    return table.unpack(r, 1, r.n)
  end)
end
