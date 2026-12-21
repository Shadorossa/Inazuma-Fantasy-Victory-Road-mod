-- The host part of victoryroaddeluxe_skill_board_menu: the board's extension points (Features/SkillBoard/Menus/extension_points.toml).
-- A declared entry names a Lua function of this script's VM, called f(phase, ctx): "available" and "guide" for a row action,
-- an X action or an L2 action, "guide" and "press" for the footer button; "press" runs as the screen's action coroutine; "move_detail"
-- for a move detail entry, each time the move detail window changes (ctx.move is 0 when it is hidden).
Board.HOST = {
  ROW = "VictoryRoadDeluxe.skill_board.row_action",
  X = "VictoryRoadDeluxe.skill_board.x_action",
  L2 = "VictoryRoadDeluxe.skill_board.l2_action",
  BUTTON = "VictoryRoadDeluxe.skill_board.footer_button",
  MOVE_DETAIL = "VictoryRoadDeluxe.skill_board.move_detail",
}
local BUTTON_LABEL = @crc:_text_cmd01@
local BUTTON_KEY = @crc:_text_btn01@
local host_entries = {}
local host_noted = {}
local move_detail_listeners = {}

-- The entries of one extension point in their declared order, read once per visit.
local function entries_of(host)
  if host_entries[host] ~= nil then
    return host_entries[host]
  end
  local out = {}
  for _, e in ipairs(VRFW.menu.entries(host)) do
    if e.kind == "lua" and type(e.value) == "string" and e.value ~= "" then
      out[#out + 1] = {key = e.key or e.value, text = e.text, path = e.value}
    end
  end
  host_entries[host] = out
  if #out > 0 then
    Board.log("extension point", host, #out, "entries")
  end
  return out
end

local function resolve(path)
  local value = _ENV
  for part in path:gmatch("[^.]+") do
    if type(value) ~= "table" then
      return nil
    end
    value = value[part]
  end
  return type(value) == "function" and value or nil
end

-- Calls the entry's function under pcall; a failure or a missing function is logged once per entry and phase.
local function call(entry, phase, ctx)
  local fn = resolve(entry.path)
  local ok, answer = false, "no function " .. entry.path
  if fn ~= nil then
    ok, answer = pcall(fn, phase, ctx)
  end
  if not ok then
    local note = entry.key .. ":" .. phase
    if not host_noted[note] then
      host_noted[note] = true
      Board.log("extension entry failed", entry.key, phase, tostring(answer))
    end
    return nil
  end
  return answer
end

-- The label of an entry: a text row id, a text row name, or the words themselves.
local function entry_text(entry)
  if type(entry.text) == "number" then
    return Board.text(entry.text)
  elseif type(entry.text) == "string" and entry.text ~= "" then
    local s = Board.text(VRFW.crc32(entry.text))
    return s ~= "" and s or entry.text
  end
  return ""
end

-- What an entry's function is told: the player, the row and its board slot and move, the dock and its formation, and the
-- screen's helpers.
local function context(entry, row)
  return {key = entry.key, chara = chara, row = row, slot = row ~= nil and Board.slot_of(row) or nil,
    move = row ~= nil and Board.move_at(row) or 0, dock_number = dock_number, dock_type = dock_type, formation = formation,
    screen = Board.api}
end

-- The first entry of `host` available on row `row`, and its context. A row that is not editable (closed by level, or the
-- board read-only) offers no action at all: the keys, their guide marks and the side hints all ask here, so a padlocked
-- row can not be raised, swapped or given partners by a key (the click path asks the same through `editable`).
local function available_entry(host, row)
  if row == nil or Board.read_only() or Board.locked(row) then
    return nil
  end
  for _, e in ipairs(entries_of(host)) do
    local ctx = context(e, row)
    if call(e, "available", ctx) == true then
      return e, ctx
    end
  end
  return nil
end

--- Adds the guide entries of the row actions available on row `row`: `keys` = { { host, guide key } } in guide order.
function Board.add_row_guides(list, row, keys)
  for _, pair in ipairs(keys) do
    local e, ctx = available_entry(pair[1], row)
    if e ~= nil and call(e, "guide", ctx) ~= false and type(e.text) ~= "nil" then
      local text = type(e.text) == "number" and e.text or VRFW.crc32(tostring(e.text))
      list[#list + 1] = {text = text, icon = pair[2].icon, command = pair[2].command, offset = 18}
    end
  end
end

--- The name of the action of `host` available on row `row` that the row shows beside it: its "guide" answers false, so the
--- footer guide leaves it out. Nil when there is none.
function Board.side_action(host, row)
  local e, ctx = available_entry(host, row)
  if e == nil or call(e, "guide", ctx) ~= false then
    return nil
  end
  local text = entry_text(e)
  return text ~= "" and text or nil
end

--- Runs the action of extension point `host` (Board.HOST.ROW, X or L2) available on row `row` as the screen's action.
function Board.run_row_action(host, row)
  local e, ctx = available_entry(host, row)
  if e == nil then
    return
  end
  Board.log("row action", host, e.key, "row", row)
  Board.run(function()
    call(e, "press", ctx)
  end)
end

--- The footer button's entry (the first declared one; the others are logged once), or nil when none is declared.
function Board.button_entry()
  local list = entries_of(Board.HOST.BUTTON)
  if #list > 1 and not host_noted.button_room then
    host_noted.button_room = true
    Board.log("footer button: one slot,", list[1].key, "has it,", #list - 1, "more not shown")
  end
  return list[1]
end

--- The guide line the footer button's entry gives, or nil.
function Board.button_guide()
  local e = Board.button_entry()
  if e == nil then
    return nil
  end
  local line = call(e, "guide", context(e, nil))
  return type(line) == "string" and line or nil
end

function Board.button_setup(layer, instance)
  local e = Board.button_entry()
  if e == nil then
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, layer, instance, false)
    return
  end
  funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, layer, BUTTON_LABEL, entry_text(e), instance)
  funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, layer, BUTTON_KEY, "", instance)
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, layer, instance, @crc:cursor@, false)
end

function Board.button_press()
  local e = Board.button_entry()
  if e == nil then
    return
  end
  Board.log("footer button", e.key)
  Board.sound("DECIDE")
  call(e, "press", context(e, nil))
end

--- Tells every listener and every move detail entry which move the move detail window shows now (0 when it is hidden).
function Board.move_detail_changed(move)
  for key, listener in pairs(move_detail_listeners) do
    local ok, err = pcall(listener, move)
    if not ok and not host_noted[key] then
      host_noted[key] = true
      Board.log("move detail listener failed", key, tostring(err))
    end
  end
  for _, e in ipairs(entries_of(Board.HOST.MOVE_DETAIL)) do
    call(e, "move_detail", {key = e.key, chara = chara, move = move, screen = Board.api})
  end
end

-- The helpers an entry's function may use.
Board.api = {
  chara = function() return chara end,
  -- The shown dock: its number, its type (2 the story party) and its formation.
  dock = function() return dock_number, dock_type, formation end,
  refresh = function() return Board.refresh() end,
  sound = function(name) return Board.sound(name) end,
  text = function(id, ...) return Board.text(id, ...) end,
  menu = function() return Board.MENU end,
  run_child_menu = function(menu) return Board.run_child_menu(menu) end,
  -- The training mode on the board (call it inside "press"); it answers false when its layers are not in the screen.
  training = function() return Board.training_run() end,
  detail_layer = Board.move_detail_layer,
  -- The top-left corner of a move window's «IA activada» tag (screen units, y up; default the move detail window), nil
  -- while it is hidden: parts drawn under the tag (Basic QOL's combo partner row) start there.
  ai_tag_place = function(layer, instance) return Board.ai_tag_place(layer, instance) end,
  -- The row cursor layer, which an action that draws its own list over the board hides meanwhile.
  cursor_layer = function() return L_CURSOR end,
  on_move_detail = function(key, listener) move_detail_listeners[key] = listener end,
}

--- Opens menu `menu` over the board and waits for it to close (call it inside "press"); the board is redrawn after.
function Board.run_child_menu(menu)
  Board.open_child_menu(menu)
  Board.child_menu_closed()
end

--- The entries of extension point `host` and the call of one entry's function (phase, ctx), for the screen's other parts.
Board.host_entries = entries_of
Board.host_call = call

function Board.host_init()
  host_entries = {}
end

-- Other files of this script's VM reach the screen's helpers here.
VictoryRoadDeluxe.skill_board_screen = Board.api
