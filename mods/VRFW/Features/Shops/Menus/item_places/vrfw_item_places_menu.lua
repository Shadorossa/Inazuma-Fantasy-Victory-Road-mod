-- vrfw_item_places_menu: the window «Where to get it» (its [[VRFW.MenuScreen]] in menu.toml beside this file;
-- docs/framework/shop-locks.md). Left, the places that give the item the opening menu asked for (VRFW.item_places,
-- CMND_VRFW_ITEM_PLACES): one row per Chronicle match or chain board tile. Right, the focused one: the team's crest and
-- name, its saga or chain, then the battles that give it (Chronicle) or the way to its tile (chain board). Up / Down
-- move, Accept / Back close. It draws on its own events only. Layout and sounds: VRFW's options.toml [config.item_places];
-- pictures: the chain board's screen art roles; box and text colours: the UI palette.
INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")

-- The plain shape and tint of each chain board picture no mod declares (docs/framework/screen-art.md), and of the shade
-- and the road between two tiles.
local FALLBACK = {
  dim = {"square", {0, 0, 0}},
  road = {"square", {0.45, 0.48, 0.52}},
  road_done = {"square", {1, 0.86, 0.35}},
  ring = {"ring", {1, 0.86, 0.35}},
  tile_start = {"circle", {0.35, 0.6, 0.95}},
  tile_done = {"circle", {0.85, 0.66, 0.25}},
  tile_open = {"circle", {0.85, 0.87, 0.9}},
  tile_locked = {"circle", {0.35, 0.38, 0.42}},
  tile_hidden = {"circle", {0.35, 0.38, 0.42}},
  tile_chest = {"circle", {0.55, 0.5, 0.75}},
  icon_start = {"arrow_r", {1, 1, 1}},
  icon_chest = {"square", {0.85, 0.6, 0.25}},
  icon_chest_open = {"square", {0.5, 0.4, 0.25}},
  icon_schest = {"square", {0.95, 0.75, 0.3}},
  icon_schest_open = {"square", {0.5, 0.4, 0.25}},
  icon_blocked = {"square", {0.85, 0.25, 0.25}},
  icon_unblocked = {"square", {0.35, 0.8, 0.45}},
  icon_check = {"circle", {0.24, 0.9, 0.47}},
  icon_lock = {"square", {0.75, 0.75, 0.78}},
}
local FALLBACK_ANY = {"square", {1, 1, 1}}

-- The screen whose pictures the tiles, locks and ticks are.
local ART = "chain_board"

local S = {
  names = nil,             -- the layer and command hashes, made in OnInit
  layout = nil,            -- [config.item_places]
  rows = {},               -- the places (CMND_VRFW_ITEM_PLACES); Resolve completes a chain one
  boards = {},             -- chain key -> its board (VRFW.chain.by_key), false when there is none
  sel = 1,                 -- the focused row
  top = 1,                 -- the first row shown
  zones = {},              -- row -> { x, y, hw, hh }: the pointer boxes of the last drawing
  ready = false,
  closing = false,
  lost = false,            -- opened with nothing to show: it closes at its first step
}
local Kit, Ptr, Log, Base = nil, nil, nil, nil

-- The layout numbers the screen draws with: a window whose layout lacks one is not shown.
local LAYOUT_NUMBERS = {"screen_w", "screen_h", "dim", "x", "y", "w", "h", "edge", "title_x", "title_y", "title_scale",
  "list_x", "list_y", "row_w", "row_h", "row_gap", "rows_shown", "tag_x", "tag_w", "tag_h", "tag_scale", "name_x",
  "lock_x", "lock_side", "scroll_gap", "scroll_w", "detail_x", "detail_w", "crest_y", "crest_side", "name_y",
  "name_scale", "saga_y", "saga_scale", "state_y", "note_scale", "badge_y", "badge_w", "badge_h", "badge_dx",
  "badge_dy", "badge_columns", "badge_lock_side", "locked_alpha", "how_y", "way_y", "way_step", "way_tiles", "tile_side", "icon_side",
  "check_side", "ring_side", "road_h", "here_y", "left_y", "priority_dim", "priority_box", "priority_row",
  "priority_part", "priority_icon", "priority_mark", "priority_text", "text_scale", "text_node_x", "char_w", "guide_offset"}

local function Menu(cmd, ...)
  return VRFW.host.menu_command(cmd, ...)
end

local function Sound(id)
  VRFW.host.command(VRFW.commands.SND_PLAY_SE, id)
end

-- The text of this window with key `key` (Texts/item_places.toml), {1} filled with `value`.
local function Text(key, value)
  local s = VRFW.host.command(VRFW.commands.TEXT_GET, VRFW.crc32("vrfw_item_places_" .. key))
  return VRFW.text_fold.fill_template(type(s) == "string" and s or "", value or "")
end

-- Every hash the screen sends: the list screen's layers (VRFW.list_screen) and this screen's own names.
local function Names()
  local crc, L = VRFW.crc32, S.layout
  local N = Base.names()
  N.menu = crc(L.menu)
  N.up, N.down, N.enter = crc("VRFW.item_places_up"), crc("VRFW.item_places_down"), crc("CMD_ENTER")
  N.sound_move, N.sound_close = crc(L.sound_move), crc(L.sound_close)
  return N
end

-- Reads the places the opening menu asked for; false when there is none or the layout lacks a number.
local function Load()
  local answer = VRFW.host.command(VRFW.commands.VRFW_ITEM_PLACES, 0)
  if type(answer) ~= "table" or type(answer.layout) ~= "table" or type(answer.rows) ~= "table" or #answer.rows == 0 then
    Log("open: no place to show: closing")
    return false
  end
  for _, key in ipairs(LAYOUT_NUMBERS) do
    if type(answer.layout[key]) ~= "number" then
      Log("open: [config.item_places] lacks the number", key, ": closing")
      return false
    end
  end
  S.layout, S.rows = answer.layout, answer.rows
  return true
end

-- What the chain row's tile asks for besides reaching it: the rank a match must be won with, or the one every match of
-- a chest's branch must be won with; nil for a plain win or chest.
local function Condition(row, tile)
  local rank = string.match(row.how, "^rank:(.+)$")
  if rank ~= nil then
    return Text("rank", VRFW.match_rank.label(rank))
  elseif row.how == "chest_a" then
    return Text("chest_rank", "A")
  elseif row.how == "chest_s" or tile.kind == "schest" then
    return Text("chest_rank", "S")
  end
  return nil
end

-- Completes a chain row with what its board says: name, crest, the way to its tile. Done when the row first shows.
local function Resolve(row)
  if row.kind ~= "chain" or row.way ~= nil then
    return
  end
  row.name, row.saga, row.crest, row.way, row.left = "", "", "", {}, 0
  local board = S.boards[row.chain]
  if board == nil then
    board = VRFW.chain.by_key(row.chain) or false
    S.boards[row.chain] = board
  end
  if not board then
    Log("no chain board", row.chain)
    return
  end
  row.saga, row.board = board.title, board
  for t, tile in ipairs(board.tiles) do
    if tile.id == row.tile then
      local closed
      row.way, row.done, row.left, closed = VRFW.chain.way_to(board, t)
      row.locked = row.locked or closed or #row.way == 0
      row.name = tile.kind ~= "match" and Text("chest") or (tile.rival ~= "" and tile.rival or tile.title)
      row.crest, row.condition = tile.emblem, Condition(row, tile)
      return
    end
  end
  Log("no tile", row.tile, "on the chain board", row.chain)
end

-- `text` in the detail box, its middle at x (moved to stay inside the box), cut when wider than `room`.
local function Centred(text, x, y, scale, role, room)
  local L = S.layout
  room = room or L.detail_w
  local size = L.text_scale * scale
  local w = Base.width(text, scale) or VRFW.text_fold.width(text, L.char_w * size)
  if w > room then
    text = VRFW.text_fold.cut(text, math.floor(VRFW.text_fold.units(text) * room / w))
    w = room
  end
  local left, right = L.detail_x - L.detail_w / 2, L.detail_x + L.detail_w / 2
  Base.line(text, math.max(left, math.min(x - w / 2, right - w)), y, scale, role)
end

-- The crest with key `key`: its large picture, or with `small` the one of the lists.
local function Crest(key, x, y, side, priority, small)
  if type(key) == "string" and key ~= "" then
    Base.sprite(VRFW.atlases.EMBLEM_FOLDER .. key .. (small and "_s" or "") .. ".g4tx", key .. (small and "_s01" or ""),
      x, y, side, side, priority)
  end
end

-- The battles of a Chronicle match that give the item: each one's own title, dimmed under a lock while it is closed.
local function DrawBattles(row)
  local L, shown = S.layout, {}
  for _, d in ipairs(row.difficulties) do
    local m = VRFW.match_difficulty.of(row.context, d.difficulty)
    if m ~= nil and m.atlas ~= "" and m.sprite ~= "" then
      shown[#shown + 1] = {m = m, open = d.open == true}
    end
  end
  local columns = math.min(L.badge_columns, #shown)
  for i, battle in ipairs(shown) do
    local column, line = (i - 1) % L.badge_columns, math.floor((i - 1) / L.badge_columns)
    local x, y = L.detail_x + (column - (columns - 1) / 2) * L.badge_dx, L.badge_y + line * L.badge_dy
    Base.sprite(battle.m.atlas, battle.m.sprite, x, y, L.badge_w, L.badge_h, L.priority_part,
      battle.open and 1 or L.locked_alpha)
    if not battle.open then
      Base.plate("icon_lock", x, y, L.badge_lock_side, L.badge_lock_side, L.priority_mark)
    end
  end
end

-- The plate and icon roles of tile `t` of the way, as the chain board draws it (a rival not reached yet stays hidden, but
-- for the tile that gives the item); icon nil = the rival's crest, false = none.
local function TileLook(row, t, goal)
  local tile, done = row.board.tiles[t], row.done[t] == true
  if tile.kind == "start" then
    return "tile_start", "icon_start"
  elseif tile.kind == "slot" then
    return "tile_hidden", false
  elseif tile.kind == "path" then
    return done and "tile_done" or "tile_locked", false
  elseif tile.kind == "blocked" then
    return "tile_chest", done and "icon_unblocked" or "icon_blocked"
  elseif tile.kind ~= "match" then
    return "tile_chest", (tile.kind == "chest" and "icon_chest" or "icon_schest") .. (done and "_open" or "")
  elseif done then
    return "tile_done", nil
  elseif goal or VRFW.chain.open(row.board, t) then
    return "tile_open", nil
  end
  return "tile_hidden", false
end

-- The way to the tile that gives the item: its last way_tiles tiles joined by a road, the done ones ticked, the goal ringed.
local function DrawWay(row)
  local L, n = S.layout, #row.way
  if n == 0 then
    return
  end
  local count = math.min(n, L.way_tiles)
  local first_x = L.detail_x - (count - 1) / 2 * L.way_step
  for k = 1, count do
    local t = row.way[n - count + k]
    local x, goal, done = first_x + (k - 1) * L.way_step, k == count, row.done[t] == true
    if k > 1 or n > count then
      -- the road to the tile before it; a longer way starts with half a road
      local length = k > 1 and L.way_step or L.way_step / 2
      Base.plate(done and "road_done" or "road", x - length / 2, L.way_y, length, L.road_h, L.priority_row)
    end
    if goal then
      Base.plate("ring", x, L.way_y, L.ring_side, L.ring_side, L.priority_part)
    end
    local plate, icon = TileLook(row, t, goal)
    Base.plate(plate, x, L.way_y, L.tile_side, L.tile_side, L.priority_part)
    if icon == nil then
      Crest(row.board.tiles[t].emblem, x, L.way_y, L.icon_side, L.priority_icon, true)
    elseif icon then
      Base.plate(icon, x, L.way_y, L.icon_side, L.icon_side, L.priority_icon)
    end
    if done and t ~= row.board.start then
      local corner = (L.tile_side - L.check_side) / 2
      Base.plate("icon_check", x + corner, L.way_y + corner, L.check_side, L.check_side, L.priority_mark)
    end
    if goal then
      Centred(Text("here"), x, L.here_y, L.note_scale, "text")
    end
  end
  Centred(row.left > 0 and Text("left", row.left) or Text("reached"), L.detail_x, L.left_y, L.note_scale, "text")
end

local function DrawDetail(row)
  local L = S.layout
  Crest(row.crest, L.detail_x, L.crest_y, L.crest_side, L.priority_part)
  Centred(row.name, L.detail_x, L.name_y, L.name_scale, "text")
  if row.saga ~= "" then
    Centred(row.saga, L.detail_x, L.saga_y, L.saga_scale, "text_dim")
  end
  if row.locked then
    Centred(Text("locked"), L.detail_x, L.state_y, L.note_scale, "text")
  end
  if row.kind == "chain" then
    if row.condition ~= nil then
      Centred(row.condition, L.detail_x, L.how_y, L.note_scale, "text")
    end
    DrawWay(row)
  else
    DrawBattles(row)
  end
end

local function DrawRow(i, y)
  local L, row = S.layout, S.rows[i]
  local focused, alpha = i == S.sel, row.locked and L.locked_alpha or 1
  local middle = L.list_x + L.row_w / 2
  Base.fill(focused and "row_focus" or "row", middle, y, L.row_w, L.row_h, L.priority_row)
  Base.fill("band", L.list_x + L.tag_x + L.tag_w / 2, y, L.tag_w, L.tag_h, L.priority_part, alpha)
  local tag = Text(row.kind)
  local size = L.text_scale * L.tag_scale
  local tag_w = Base.width(tag, L.tag_scale) or VRFW.text_fold.width(tag, L.char_w * size)
  Base.line(tag, L.list_x + L.tag_x + (L.tag_w - tag_w) / 2, y, L.tag_scale, "band_text")
  local room = L.row_w - L.name_x - (row.locked and L.lock_x + L.lock_side / 2 or 0)
  Base.line(VRFW.text_fold.fit(row.name, room, L.text_scale, L.char_w), L.list_x + L.name_x, y, 1,
    focused and "band_text" or (row.locked and "text_dim" or "text"))
  if row.locked then
    Base.plate("icon_lock", L.list_x + L.row_w - L.lock_x, y, L.lock_side, L.lock_side, L.priority_part)
  end
  S.zones[i] = {x = middle, y = y, hw = L.row_w / 2, hh = L.row_h / 2}
end

local function DrawNow()
  local L = S.layout
  local last = math.min(#S.rows, S.top + L.rows_shown - 1)
  for i = S.top, last do
    Resolve(S.rows[i])
  end
  Base.begin()
  S.zones = {}
  local x, y = L.x + L.w / 2, L.y + L.h / 2
  Base.plate("dim", L.screen_w / 2, L.screen_h / 2, L.screen_w, L.screen_h, L.priority_dim, L.dim)
  Base.fill("cell", x, y, L.w + 2 * L.edge, L.h + 2 * L.edge, L.priority_box)
  Base.fill("panel_alt", x, y, L.w, L.h, L.priority_box)
  Base.line(Text("title"), L.x + L.title_x, L.y + L.title_y, L.title_scale, "text")
  for i = S.top, last do
    DrawRow(i, L.list_y + (i - S.top) * (L.row_h + L.row_gap) + L.row_h / 2)
  end
  if #S.rows > L.rows_shown then
    local tall = L.rows_shown * (L.row_h + L.row_gap) - L.row_gap
    local thumb = tall * L.rows_shown / #S.rows
    local at = L.list_x + L.row_w + L.scroll_gap
    Base.fill("cell", at, L.list_y + tall / 2, L.scroll_w, tall, L.priority_row)
    Base.fill("row_focus", at, L.list_y + tall * (S.top - 1) / #S.rows + thumb / 2, L.scroll_w, thumb, L.priority_part)
  end
  DrawDetail(S.rows[S.sel])
  Base.finish()
  Menu(VRFW.commands.SET_LAYER_VISIBLE, S.names.cursor, 0, false)
  Menu(VRFW.commands.SET_LAYER_VISIBLE, S.names.guide_line, 0, false)
end

-- Draws the window; a draw that fails is logged and closes the screen on the next frame (Step).
local function Draw()
  Base.safe_draw(DrawNow, Log, function() S.ready, S.lost = false, true end)
end

-- The footer: the game's button guide with only Accept; Back is the game's return arrow guide.
local function UpdateButtonGuide()
  local N = S.names
  Menu(VRFW.commands.GUIDE_TEXTS, N.menu, N.button_guide, {VRFW.menu_keys.TEXT_ACCEPT}, {VRFW.menu_keys.GLYPH_ENTER},
    {S.layout.guide_offset}, {}, {})
  Menu(VRFW.commands.GUIDE_KEYS, N.menu, N.button_guide, {N.enter})
end

-- Focuses row `i`, the list scrolled to show it.
local function Select(i)
  if S.rows[i] == nil or i == S.sel then
    return
  end
  local shown = S.layout.rows_shown
  S.sel = i
  S.top = math.max(math.min(S.top, i), i - shown + 1)
  Sound(S.names.sound_move)
  Draw()
end

local function Close()
  if S.ready then
    Sound(S.names.sound_close)
    S.ready, S.closing = false, true
  end
end

-- Draws again once the textures a drawing waited for are in (the screen kit's redraw), while the screen is open.
local function DrawWhenOpen()
  if S.ready and not S.lost then
    Draw()
  end
end

function OnInit()
  Log = VRFW.logger.new("item_places")
  S.ready, S.closing, S.lost, S.zones, S.boards, S.sel, S.top = false, false, false, {}, {}, 1, 1
  if not Load() then
    S.names, S.lost = nil, true
    return
  end
  Base = VRFW.list_screen.new({plate = "vrfw_item_places_plate", text = "vrfw_item_places_text"})
  S.names = Names()
  if Kit ~= nil then
    Kit.reset()           -- an earlier opening's paints go with its kit
  end
  Kit = VRFW.screen_kit.new({log = Log, art = VRFW.screen_art.get(ART), fallback = FALLBACK, fallback_any = FALLBACK_ANY,
    redraw = DrawWhenOpen})
  Ptr = Kit.pointer()
  for _, path in ipairs(VRFW.screen_art.atlases(ART)) do
    Kit.texture(path)
  end
  Base.start(Kit, S.layout)
  Log("open", #S.rows, "place(s)")
end

-- The pool layers' instances are opened once the header layer opens (the screen's first layer).
function OnSetupLayer(layer, idx)
  local N = S.names
  if N == nil then
    return
  end
  Kit.forget()
  if layer == N.header then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, N.header, 0, false)
    local why = Base.open_pools()
    if why ~= nil then
      Log("open:", why, ": closing")
      S.lost = true
    end
  elseif Base.setup_layer(layer, idx) then
    return
  elseif layer == N.background or layer == N.guide_line then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, 0, false)
  elseif layer == N.button_guide then
    UpdateButtonGuide()
  end
end

function OnOpenLayer(layer, idx)
  local N = S.names
  if N == nil then
    return
  end
  Kit.forget()
  if Base.is_anchor_open(layer, idx) then
    Base.open_anchor()
    Menu(VRFW.commands.SET_LAYER_VISIBLE, N.background, 0, false)
    Menu(VRFW.commands.SET_LAYER_VISIBLE, N.header, 0, false)
    UpdateButtonGuide()
    Draw()
    Base.ready(Ptr)
    S.ready = true
  elseif layer == N.header or layer == N.background or layer == N.guide_line then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, 0, false)
  end
end

-- Accept closes; over a row the pointer takes it (PollPointer).
local function Accept()
  if S.ready then
    Kit.key_reported("ENTER")
    if not Ptr.owns() then
      Close()
    end
  end
end

function OnDecideFocus()
  Accept()
end

function OnEnter(layer)
  if S.names ~= nil and Base.is_footer(layer) then
    return 1
  end
  Accept()
end

function OnFunction(a1, a2)
  local N = S.names
  if N == nil or not S.ready then
    return 1
  end
  local id = (a1 == N.up or a1 == N.down) and a1 or a2
  if id == N.up or id == N.down then
    Ptr.key_step()
    Select(S.sel + (id == N.up and -1 or 1))
  end
  return 1
end

function OnBack()
  Close()
  return 1
end

-- One frame of the pointer: a click on a row focuses it (Accept over the focused one closes), the wheel moves the focus.
local function PollPointer()
  local ev = Kit.poll_pointer(S.zones)
  if type(ev.click) == "number" then
    Kit.key_reported("ENTER")
    if ev.click == S.sel and not Ptr.mouse_left() then
      Close()
    else
      Select(ev.click)
    end
  elseif type(ev.wheel) == "number" then
    Select(S.sel + (ev.wheel < 0 and -1 or 1))
  end
end

-- The window's id when it opened with nothing to show (its name from the same [config.item_places]).
local function OwnMenu()
  return S.names ~= nil and S.names.menu or VRFW.crc32(VRFW.host.config("VRFW", "item_places.menu", "string"))
end

function Step()
  if S.lost or S.closing then
    if S.closing then
      Base.release()
    end
    S.lost, S.closing = false, false
    VRFW.host.command(VRFW.commands.CLOSE_MENU_OBJECT, OwnMenu())
  elseif S.ready then
    PollPointer()
  end
end
