-- victoryroaddeluxe_stadium_menu: the home stadium of a team, over the team dock that opens it. Every stadium in a
-- honeycomb (VRFW.honeycomb) with its photo, «none» first; the seasons as tabs. Draws on the player's events, and once more
-- in a frame in which photos came in. Layout and sounds: VictoryRoadDeluxe's options.toml [config.home_stadium.screen].
INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")   -- the header helpers

local MOD, CONFIG = "VictoryRoadDeluxe", "home_stadium.screen."
local SCREEN, SET = "victoryroaddeluxe_stadium_menu", "VictoryRoadDeluxe.HomeStadium.set"
local TEXT = "VictoryRoadDeluxe.home_stadium_"
local KEY_BEFORE, KEY_AFTER = "<CMD_FUNCL1>", "<CMD_FUNCR1>"
local NONE = 0                      -- the map of «no home stadium»
local ORDERS = {"game", "name", "season"}

-- The layout: single numbers, boxes {left, top, width, height} and sounds, with the honeycomb's own (VRFW.honeycomb).
-- `tabs`, `name_box` = a middle and a size; `photo`, `tab_plate`, `tab_icon` = a size; `none` = a step from a cell's centre
-- and a size.
local LAYOUT = {numbers = {"text_scale", "text_node_x", "text_box", "char_w", "line_h", "least_scale", "priority_panel",
  "priority_text", "tab_pitch", "tab_ends", "tab_key", "key_scale", "plate_alpha", "name_pad", "name_room", "name_scale"},
  boxes = {"photo", "none", "lock", "scroll", "tabs", "tab_plate", "tab_icon", "name_box"},
  sounds = {"sound_move", "sound_pick", "sound_back", "sound_refused"}}

-- The VRFW UI palette roles of the bar of the tabs and of the name box: the same in both modes.
local ROLE = {plate = "mods_button", chosen = "mods_cover_count", chosen_icon = "mods_button", name = "mods_cover_count"}

local S = {}
local Kit, Ptr, Log, Base, L, N, Comb = nil, nil, nil, nil, nil, nil, nil
local Home = nil                    -- VictoryRoadDeluxe.HomeStadium (Patches/all/100_home_stadium.lua)

local function Menu(cmd, ...)
  return VRFW.host.menu_command(cmd, ...)
end

local function Sound(name)
  VRFW.host.command(VRFW.commands.SND_PLAY_SE, L[name])
end

local function T(name, ...)
  return VRFW.text_fold.fill_template(Kit.text(VRFW.crc32(TEXT .. name)), ...)
end

-- ---- the stadiums ----

-- The focused stadium.
local function Stadium()
  return S.shown[S.sel + 1]
end

-- «None», every stadium in the game's order and the tabs: every season first, then each one with a stadium.
local function Load()
  S.worn = Home.get(S.set)
  S.none = {map = NONE, name = T("none"), own = true}
  S.stadiums = Home.stadiums()
  local all = VRFW.atlases.LIST_TAB_ICONS
  S.tabs = {{atlas = all, sprite = "icon_list_tab_all01", atlas_off = all, sprite_off = "icon_list_tab_all01_off"}}
  local place = {}
  for _, season in ipairs(Home.seasons()) do
    S.tabs[#S.tabs + 1] = season
    place[season.series] = #S.tabs
  end
  for i, stadium in ipairs(S.stadiums) do
    stadium.game = i
    stadium.season = place[stadium.series] or #S.tabs + 1
    stadium.key = VRFW.text_fold.fold(stadium.name)
  end
end

-- Whether stadium `a` goes before `b` in the order the player chose; the game's order settles a tie.
local function Before(a, b)
  local order = ORDERS[S.order]
  local x, y = a.game, b.game
  if order == "name" and a.key ~= b.key then
    x, y = a.key, b.key
  elseif order == "season" and a.season ~= b.season then
    x, y = a.season, b.season
  end
  return x < y
end

-- The stadiums of the chosen tab and filter after «none»; the focus stays on stadium `map`, or goes to the first cell.
local function Filter(map)
  local series = S.tabs[S.tab].series
  local found = {}
  for _, stadium in ipairs(S.stadiums) do
    if (series == nil or stadium.series == series) and (stadium.own or not S.only_own) then
      found[#found + 1] = stadium
    end
  end
  table.sort(found, Before)
  S.shown, S.sel = {S.none}, 0
  for i, stadium in ipairs(found) do
    S.shown[i + 1] = stadium
    if stadium.map == map then
      S.sel = i
    end
  end
end

-- ---- drawing ----

local DrawAll, Focus, Accept, Season

-- What a cell holds: the photo of its stadium, or the sign of «none».
local function Picture(_, i, x, y)
  local stadium = i ~= nil and S.shown[i + 1] or nil
  if stadium == nil then
    return
  elseif stadium.map == NONE then
    Comb.sprite("none", x + L.none.x, y + L.none.y, L.none.w, L.none.h, L.priority_icon)
    return
  end
  local path = stadium.own and stadium.photo or stadium.photo_off
  if path ~= nil then
    Base.sprite(path, path:match("([^/]+)%.g4tx$"), x, y, L.photo.x, L.photo.y, L.priority_icon)
  end
end

local function Honeycomb()
  Comb.draw({count = #S.shown, focus = S.sel, picture = Picture,
    state = function(i)
      local stadium = S.shown[i + 1]
      return stadium.map == S.worn and "worn" or stadium.own and "own" or "missing"
    end,
    hover = function(i) Focus(i) end,
    click = function(i)
      Focus(i)
      Accept()
    end})
end

-- Key glyph `key` with its middle at x.
local function KeyGlyph(key, x)
  local w = Base.width(key, L.key_scale) or 2 * L.char_w * L.text_scale * L.key_scale
  Base.queue(key, x - w / 2, L.tabs.y, L.key_scale)
end

-- The bar of the seasons, as wide as its tabs need.
local function Tabs()
  local bar, count = L.tabs, #S.tabs
  local pitch = math.min(L.tab_pitch, (bar.w - 2 * L.tab_ends) / count)
  local w = count * pitch + 2 * L.tab_ends
  Base.box(ROLE.plate, bar.x - w / 2, bar.y - bar.h / 2, w, bar.h, L.priority_panel, L.plate_alpha)
  for i, tab in ipairs(S.tabs) do
    local x = bar.x + (i - (count + 1) / 2) * pitch
    if i == S.tab then
      Base.shape("slant_wide", ROLE.chosen, x, bar.y, L.tab_plate.x, L.tab_plate.y, L.priority_cell)
      Base.sprite(tab.atlas, tab.sprite, x, bar.y, L.tab_icon.x, L.tab_icon.y, L.priority_icon, 1, ROLE.chosen_icon)
    else
      Base.sprite(tab.atlas_off, tab.sprite_off, x, bar.y, L.tab_icon.x, L.tab_icon.y, L.priority_icon)
    end
    Base.zone("season" .. i, x - pitch / 2, bar.y - bar.h / 2, pitch, bar.h, nil, function() Season(i) end)
  end
  KeyGlyph(KEY_BEFORE, bar.x - w / 2 + L.tab_key)
  KeyGlyph(KEY_AFTER, bar.x + w / 2 - L.tab_key)
end

local function Name()
  local box, name = L.name_box, Stadium().name
  local wide = Base.text(name, box.x, box.y, {scale = L.name_scale, role = ROLE.name, align = "centre", room = L.name_room})
  local w = math.max(box.w, wide + 2 * L.name_pad)
  Base.box(ROLE.plate, box.x - w / 2, box.y - box.h / 2, w, box.h, L.priority_panel, L.plate_alpha)
end

-- Writes the footer again only when its prompts change: in the guide of the menu that lent its own, else in this screen's.
local function UpdateButtonGuide()
  local shown = tostring(S.only_own) .. S.order
  if S.prompts == shown then
    return
  end
  S.prompts = shown
  local keys = VRFW.menu_keys
  VRFW.footer_prompts.set(SCREEN, S.guide_owner or N.menu, {
    {text = VRFW.crc32(TEXT .. "choose"), icon = keys.GLYPH_ENTER, command = VRFW.name_ids.CMD_ENTER},
    {text = VRFW.crc32(TEXT .. (S.only_own and "filter_own" or "filter_all")), icon = keys.GLYPH_FUNC1, command = @crc:CMD_FUNC1@},
    {text = VRFW.crc32(TEXT .. "order_" .. ORDERS[S.order]), icon = keys.GLYPH_FUNC2, command = @crc:CMD_FUNC2@},
  }, {guide = N.button_guide})
end

local function DrawNow()
  Base.begin()
  Honeycomb()
  Tabs()
  Name()
  Base.finish()
  Menu(VRFW.commands.SET_LAYER_VISIBLE, N.cursor, 0, false)
  Menu(VRFW.commands.SET_LAYER_VISIBLE, N.guide_line, 0, false)
  UpdateButtonGuide()
end

function DrawAll()
  S.dirty = false
  Base.safe_draw(DrawNow, Log, function() S.ready, S.lost = false, true end)
end

-- ---- what the player does ----

-- The focus goes to cell `i` (0-based) of the ones shown.
function Focus(i)
  if i == S.sel or S.shown[i + 1] == nil then
    return
  end
  S.sel = i
  Sound("sound_move")
  DrawAll()
end

local function Move(direction)
  return function()
    Focus(Comb.move(S.sel, direction, #S.shown))
  end
end

-- Fills the cells again after a change of tab, filter or order.
local function Refill()
  Filter(Stadium().map)
  Sound("sound_move")
  DrawAll()
end

function Season(i)
  if i ~= S.tab then
    S.tab = i
    Refill()
  end
end

-- The tab `step` places away, the last one beside the first.
local function Turn(step)
  return function()
    Season((S.tab - 1 + step) % #S.tabs + 1)
  end
end

local function ToggleFilter()
  S.only_own = not S.only_own
  Refill()
end

local function NextOrder()
  S.order = S.order % #ORDERS + 1
  Refill()
end

local function Leave()
  S.ready, S.lost = false, true
end

function Accept()
  local stadium = Stadium()
  if not stadium.own then
    -- the window «How to get it» (docs/framework/how-to-get.md) of the stadium's own item
    local photo = stadium.photo and {atlas = stadium.photo, sprite = stadium.photo:match("([^/]+)%.g4tx$"), hexagon = true} or nil
    Base.start_task(function()
      VRFW.how_to_get.open(stadium.item, {name = stadium.name, picture = photo, menu = N.menu, back = function()
        Load()
        Filter(stadium.map)
        DrawAll()
      end})
    end)
    return
  end
  local saved = Home.set(S.set, stadium.map)
  Log("team", S.set, "home stadium", stadium.map ~= NONE and stadium.name or "none", saved and "saved" or "not saved")
  Sound(saved and "sound_pick" or "sound_refused")
  if saved then
    Leave()
  end
end

-- ---- the screen's callbacks ----

function OnInit()
  Log = VRFW.logger.new("home_stadium")
  S = {sel = 0, tab = 1, order = 1, only_own = false, ready = false, lost = false, dirty = false}
  L = VRFW.list_screen.layout(MOD, CONFIG, VRFW.honeycomb.names(LAYOUT))
  Home = VictoryRoadDeluxe.HomeStadium
  S.set = VRFW.param.take(SET)
  S.guide_owner = VRFW.param.take(VRFW.menu_keys.GUIDE_OWNER)   -- the menu whose button guide this screen writes; nil = its own
  Base = VRFW.list_screen.new({plate = "victoryroaddeluxe_stadium_plate", text = "victoryroaddeluxe_stadium_text"})
  Comb = VRFW.honeycomb.new(Base, L)
  N = Base.names()
  N.menu = VRFW.crc32(SCREEN)
  N.keys = {}
  local runs = {season_before = Turn(-1), season_after = Turn(1), filter = ToggleFilter, sort = NextOrder}
  for _, direction in ipairs({"left", "right", "up", "down"}) do
    runs[direction] = Move(direction)
  end
  for name, run in pairs(runs) do
    N.keys[VRFW.crc32(TEXT .. name)] = run
  end
  -- each photo that comes in asks for one drawing of the next frame: a photo that never comes holds no other back
  Kit = VRFW.screen_kit.new({log = Log, on_texture = function() S.dirty = true end})
  Ptr = Kit.pointer()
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
    DrawAll()
    Base.ready(Ptr)
    S.ready = not S.lost
    Log("open: team", S.set, "stadiums", #S.stadiums, "seasons", #S.tabs - 1)
  elseif Unused(layer) then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, 0, false, N.menu)
  end
end

-- Accept on the focused stadium (a pointer click is handled by its box, in Step).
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

-- frame-calls: the pointer only (VRFW.pointer asks the game in a frame with input news), and one drawing in a frame in which
-- photos came in.
function Step()
  if S.closed then
    return
  elseif Base.busy() then
    Base.step_task(Log, Ptr)
  elseif S.lost then
    S.lost, S.closed = false, true
    Base.release()
    VRFW.host.command(VRFW.commands.CLOSE_MENU_OBJECT, N.menu)
  elseif S.ready then
    if S.dirty then
      DrawAll()
    end
    local step = Base.point()
    if step ~= nil then
      Move(step < 0 and "up" or "down")()
    end
  end
end
