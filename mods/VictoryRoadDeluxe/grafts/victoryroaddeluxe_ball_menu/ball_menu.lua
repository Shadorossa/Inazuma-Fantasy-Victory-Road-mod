-- victoryroaddeluxe_ball_menu: the ball a team plays with, over the team dock that opens it. Every ball of the mods in a
-- honeycomb on the left (the ones the player has, the ones he does not, the one the team plays with), the focused one
-- turning in 3D on the right with its name and description. The balls, whether one is chosen and the ball the menu's
-- model draws are VRFW's (docs/framework/ball.md). Draws on the player's events only; Step turns the model. Layout,
-- sounds and view: VictoryRoadDeluxe's options.toml [config.team_ball.screen] and [config.team_ball.view].
INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")   -- the header helpers

--@lib vrfw_menu_kit.lua#Keys
--@lib vrfw_menu_kit.lua#CharaModel
--@lib vrfw_model_view.lua#ModelView
--@lib vrfw_model_view.lua#Turntable

local MOD, CONFIG = "VictoryRoadDeluxe", "team_ball.screen."
local SCREEN, SET = "victoryroaddeluxe_ball_menu", "VictoryRoadDeluxe.TeamBall.set"
local TEXT = "VictoryRoadDeluxe.team_ball_"
local ATLAS = "#/menu/220_img/team_ball_ui/team_ball_ui.g4tx"
local WORD_ATLAS, WORD = "#/menu/220_img/team_ball_word/<LG>/team_ball_word.g4tx", "team_ball_word"
local GAME_BALL = ""                -- the key of the game's own ball

-- The layout: single numbers, boxes {left, top, width, height} and sounds, with the honeycomb's own (VRFW.honeycomb).
-- `ball`, `word`, `shadow` = a centre and a size.
local LAYOUT = {numbers = {"text_scale", "text_node_x", "text_box", "char_w", "line_h", "least_scale", "priority_panel",
  "priority_text", "icon", "normal_icon", "missing_alpha",
  "bar_w", "plate_alpha", "plate_pad", "name_y", "description_y", "name_gap", "name_scale", "description_scale", "model_wait", "close_wait"},
  boxes = {"word", "ball", "shadow", "plate"},
  sounds = {"sound_move", "sound_pick", "sound_back", "sound_refused"}}

-- The VRFW UI palette roles of the plate and its texts: the same in both modes.
local ROLE = {plate = "mods_button", bar = "row_focus", name = "mods_cover_count", text = "mods_cover_ink", dim = "mods_tab_off"}

local S = {}
local Kit, Ptr, Log, Base, L, N, Comb, Model = nil, nil, nil, nil, nil, nil, nil, nil
local DrawAll

local function Menu(cmd, ...)
  return VRFW.host.menu_command(cmd, ...)
end

local function Sound(name)
  VRFW.host.command(VRFW.commands.SND_PLAY_SE, L[name])
end

local function T(name, ...)
  return VRFW.text_fold.fill_template(Kit.text(VRFW.crc32(TEXT .. name)), ...)
end

-- ---- the balls ----

-- The focused ball.
local function Ball()
  return S.shown[S.sel + 1]
end

-- Every ball: the game's own first, then the mods' in list order.
local function Load()
  S.worn = VRFW.host.command(VRFW.commands.VRFW_BALL_GET, S.set) or GAME_BALL
  S.balls = {{key = GAME_BALL, name = T("normal"), description = T("normal_description"), model = 0, own = true}}
  local balls = VRFW.host.command(VRFW.commands.VRFW_BALL_LIST)
  for _, ball in ipairs(type(balls) == "table" and balls or {}) do
    local held = VRFW.host.command(VRFW.commands.GET_ITEM_NUM, ball.item)
    S.balls[#S.balls + 1] = {key = ball.key, item = ball.item, model = ball.model, own = type(held) == "number" and held > 0,
      name = VRFW.host.command(VRFW.commands.GET_ITEM_PARAM, ball.item, 0) or "", description = ball.description or ""}
  end
end

-- The balls the filter shows; the focus stays on ball `key`, or goes to the first one.
local function Filter(key)
  S.shown, S.sel = {}, 0
  for _, ball in ipairs(S.balls) do
    if ball.own or not S.only_own then
      S.shown[#S.shown + 1] = ball
      if ball.key == key then
        S.sel = #S.shown - 1
      end
    end
  end
end

-- ---- the 3D ball ----

-- The focused ball is asked in 3D once the focus rests on it; its flat picture shows until the model stands.
local function ModelDue()
  Model.ask(Ball())
end

-- ---- drawing ----

local function Sprite(name, x, y, w, h, priority)
  Base.sprite(ATLAS, "team_ball_ui_" .. name, x, y, w, h, priority)
end

-- The picture of `ball` centred on (x, y) with icon instance `slot`, `size` times the size it has in a cell.
local function Picture(slot, ball, x, y, size)
  if ball.item == nil then
    Sprite("normal", x, y, L.normal_icon * size, L.normal_icon * size, L.priority_icon)
    Kit.hide_off_screen(N.icon, slot)
    return
  end
  local C, side = VRFW.screen_kit.C, L.icon * size
  Kit.item_icon(N.icon, slot, ball.item, x, y, side, side)
  Kit.set(N.icon, slot, "prio", C.SET_PRIO, N.icon, slot, L.priority_icon, true)
  Kit.set(N.icon, slot, "a", C.ALPHA, N.icon, slot, 0, ball.own and 1 or L.missing_alpha)
end

local Focus, Accept

-- Every cell, with the balls the filter shows.
local function Honeycomb()
  Comb.draw({count = #S.shown, focus = S.sel, empty = true,
    state = function(i)
      local ball = S.shown[i + 1]
      return ball.key == S.worn and "worn" or ball.own and "own" or "missing"
    end,
    picture = function(slot, i, x, y)
      if i == nil then
        Kit.hide_off_screen(N.icon, slot)
      else
        Picture(slot, S.shown[i + 1], x, y, 1)
      end
    end,
    hover = function(i) Focus(i) end,
    click = function(i)
      Focus(i)
      Accept()
    end})
end

local function Detail()
  local ball, p = Ball(), L.plate
  Sprite("shadow", L.shadow.x, L.shadow.y, L.shadow.w, L.shadow.h, L.priority_panel)
  if Model.on then
    Kit.hide_off_screen(N.icon, Comb.per_page())
  else
    Picture(Comb.per_page(), ball, L.ball.x, L.ball.y, L.ball.w / L.normal_icon)
  end
  Base.box(ROLE.plate, p.x, p.y, p.w, p.h, L.priority_panel, L.plate_alpha)
  Base.box(ROLE.bar, p.x, p.y, L.bar_w, p.h, L.priority_cell)
  local x, room = p.x + L.plate_pad, p.w - 2 * L.plate_pad
  local hint = 0
  if not ball.own then
    hint = Base.text(T("missing"), p.x + p.w - L.plate_pad, p.y + L.name_y, {scale = L.description_scale, role = ROLE.dim, align = "right",
      room = room / 2})
  end
  Base.text(ball.name, x, p.y + L.name_y, {scale = L.name_scale, role = ROLE.name, room = room - hint - L.name_gap})
  Base.text(ball.description, x, p.y + L.description_y, {scale = L.description_scale, role = ROLE.text, room = room, lines = 2})
end

-- Writes the footer again only when its prompts change: in the guide of the menu that lent its own, else in this screen's.
local function UpdateButtonGuide()
  local keys, ball = VRFW.menu_keys, Ball()
  local shown = tostring(S.only_own) .. tostring(ball.own)
  if S.prompts == shown then
    return
  end
  S.prompts = shown
  local prompts = {{text = VRFW.crc32(TEXT .. (S.only_own and "filter_own" or "filter_all")), icon = keys.GLYPH_FUNC1, command = @crc:CMD_FUNC1@}}
  prompts[2] = {text = VRFW.crc32(TEXT .. (ball.own and "choose" or "how_to_get")), icon = keys.GLYPH_ENTER, command = VRFW.name_ids.CMD_ENTER}
  prompts[3] = {text = VRFW.crc32("VictoryRoadDeluxe.ModelViewerTurn"),
    icon = VRFW.crc32("VictoryRoadDeluxe.ModelViewerTurnGlyph"), mouse = false}
  VRFW.footer_prompts.set(SCREEN, S.guide_owner or N.menu, prompts, {guide = N.button_guide})
end

local function DrawNow()
  Base.begin()
  Kit.textured_quad(N.word, 0, VRFW.crc32(WORD_ATLAS), VRFW.crc32(WORD), L.word.x, L.word.y, L.word.w, L.word.h)
  Kit.set(N.word, 0, "prio", VRFW.screen_kit.C.SET_PRIO, N.word, 0, L.priority_panel, true)
  Honeycomb()
  Detail()
  Base.finish()
  Menu(VRFW.commands.SET_LAYER_VISIBLE, N.cursor, 0, false)
  Menu(VRFW.commands.SET_LAYER_VISIBLE, N.guide_line, 0, false)
  UpdateButtonGuide()
end

function DrawAll()
  Base.safe_draw(DrawNow, Log, function() S.ready, S.lost = false, true end)
end

-- ---- what the player does ----

-- The focus goes to ball `i` (0-based) of the ones shown.
function Focus(i)
  if i == S.sel or S.shown[i + 1] == nil then
    return
  end
  S.sel = i
  Sound("sound_move")
  ModelDue()
  DrawAll()
end

local function Move(direction)
  return function()
    Focus(Comb.move(S.sel, direction, #S.shown))
  end
end

local function ToggleFilter()
  local key = Ball().key
  S.only_own = not S.only_own
  Filter(key)
  Sound("sound_move")
  if Ball().key ~= key then
    ModelDue()
  end
  DrawAll()
end

local function Leave()
  S.ready, S.lost = false, true
end

-- The window «How to get it» of a ball the player does not have (docs/framework/how-to-get.md).
local function TellWhere(ball)
  Base.start_task(function()
    VRFW.how_to_get.open(ball.item, {key = ball.key, name = ball.name, menu = N.menu, back = function()
      Load()
      Filter(ball.key)
      DrawAll()
    end})
  end)
end

function Accept()
  local ball = Ball()
  if not ball.own then
    TellWhere(ball)
    return
  end
  local saved = VRFW.host.command(VRFW.commands.VRFW_BALL_SET, S.set, ball.key) == true
  Log("team", S.set, "ball", ball.key ~= GAME_BALL and ball.key or "the game's", saved and "saved" or "not saved")
  Sound(saved and "sound_pick" or "sound_refused")
  if saved then
    Leave()
  end
end

-- ---- the screen's callbacks ----

function OnInit()
  Log = VRFW.logger.new("team_ball")
  S = {sel = 0, only_own = false, ready = false, lost = false}
  L = VRFW.list_screen.layout(MOD, CONFIG, VRFW.honeycomb.names(LAYOUT))
  S.set = VRFW.param.take(SET)
  S.guide_owner = VRFW.param.take(VRFW.menu_keys.GUIDE_OWNER)   -- the menu whose button guide this screen writes; nil = its own
  local crc = VRFW.crc32
  Base = VRFW.list_screen.new({plate = "victoryroaddeluxe_ball_plate", text = "victoryroaddeluxe_ball_text"})
  Comb = VRFW.honeycomb.new(Base, L)
  N = Base.names()
  N.menu, N.icon, N.word = crc(SCREEN), crc("victoryroaddeluxe_ball_icon"), crc("victoryroaddeluxe_ball_word")
  N.model = crc("victoryroaddeluxe_ball_model")
  N.keys = {[crc("VictoryRoadDeluxe.team_ball_filter")] = ToggleFilter}
  for _, direction in ipairs({"left", "right", "up", "down"}) do
    N.keys[crc("VictoryRoadDeluxe.team_ball_" .. direction)] = Move(direction)
  end
  Kit = VRFW.screen_kit.new({log = Log, redraw = function()
    if S.ready then
      DrawAll()
    end
  end})
  Ptr = Kit.pointer()
  Model = VictoryRoadDeluxe.ball_model({layer = N.model, place = L.ball, wait = L.model_wait, log = Log,
    changed = function() DrawAll() end})
  Base.start(Kit, L)
end

-- The layers never drawn: the background, the guide line and, while another menu lends its footer, this screen's own.
local function Unused(layer)
  return layer == N.background or layer == N.guide_line
    or S.guide_owner ~= nil and (layer == N.button_guide or Base.is_footer(layer))
end

function OnSetupLayer(layer, idx)
  Kit.forget()
  if layer == N.header then
    VRFW.top_header.setup(layer, "mode_base02", VRFW.top_header.SAVE_SCREEN_TITLE)
    Menu(VRFW.commands.SET_MENU_TEXT_STRING, layer, VRFW.crc32("_text_sub_title02"), T("title"), 0)
    local why = Base.open_pools()
    if why ~= nil then
      Log("open:", why, ": closing")
      S.lost = true
    end
    for i = 0, VRFW.host.layers.count(N.icon) - 1 do
      Menu(VRFW.commands.OPEN_LAYER, N.icon, i)
    end
    Menu(VRFW.commands.OPEN_LAYER, N.word, 0)
    Menu(VRFW.commands.OPEN_LAYER, N.model, 0)
  elseif layer == N.icon or layer == N.word then
    Kit.hide_off_screen(layer, idx)
  elseif Unused(layer) then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, 0, false, N.menu)
  else
    Base.setup_layer(layer, idx)
  end
end

function OnOpenLayer(layer, idx)
  Kit.forget()
  if Base.is_anchor_open(layer, idx) then
    Base.open_anchor()
    if type(S.set) ~= "number" then
      Log("open: no team set: closing")
      S.lost = true
      return
    end
    Load()
    Filter(S.worn)
    ModelDue()
    DrawAll()
    Base.ready(Ptr)
    S.ready = not S.lost
    Log("open: team", S.set, "balls", #S.balls, "ball", S.worn ~= GAME_BALL and S.worn or "the game's")
  elseif Unused(layer) then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, 0, false, N.menu)
  end
end

-- Accept on the focused ball (a pointer click is handled by its box, in Step).
local function Decide()
  if not S.ready or Base.busy() then
    return
  end
  Kit.key_reported("ENTER")
  if not Ptr.owns() then
    Accept()
  end
end

function OnDecideFocus()
  Decide()
end

function OnEnter(layer)
  if Base.is_footer(layer) then
    return 1
  end
  Decide()
end

function OnFunction(a1, a2)
  local run = N.keys[a1] or N.keys[a2]
  if run ~= nil and S.ready and not Base.busy() then
    Ptr.key_step()
    run()
  end
  return 1
end

function OnBack()
  if S.ready and not Base.busy() then
    Sound("sound_back")
    Leave()
  end
  return 1
end

-- The screen closes once the model's slot is free, or after close_wait frames.
local function Close()
  if S.closing == nil then
    S.closing = 0
    Model.release()
  end
  S.closing = S.closing + 1
  if Model.released() or S.closing > L.close_wait then
    S.lost, S.closed = false, true
    Base.release()
    Menu(VRFW.commands.CLOSE_LAYER, N.model, 0)   -- opened by hand: the screen's own close leaves it out
    VRFW.host.command(VRFW.commands.CLOSE_MENU_OBJECT, N.menu)
    return
  end
  Model.step()
end

-- frame-calls: the pointer (VRFW.pointer asks the game in a frame with input news) and the 3D ball, which turns all the
-- time: one rotation a frame while it shows, the build's own checks while it loads.
function Step()
  if S.closed then
    return
  elseif Base.busy() then
    Base.step_task(Log, Ptr)
  elseif S.lost then
    Close()
  elseif S.ready then
    Model.step()
    local step = Base.point()
    if step ~= nil then
      Move(step < 0 and "up" or "down")()
    end
  end
end
