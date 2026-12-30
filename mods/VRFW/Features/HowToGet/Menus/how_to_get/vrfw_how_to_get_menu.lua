-- vrfw_how_to_get_menu: the window «How to get it» (its [[VRFW.MenuScreen]] in menu.toml beside this file;
-- docs/framework/how-to-get.md), a cover with a strip across the screen. Left, the item and the ways to get it; centre,
-- the picture of the chosen way in a big hexagon (the piece of the Chronicle map where the match is, with the rival's crest; the item of a shop) and the matches
-- round it; right, its details. The rows come from CMND_VRFW_HOW_TO_GET_SHOWN; what a Taisen Route holds is read from its
-- board (VRFW.chain) when its row first shows. It draws on its own events only. Layout and sounds: VRFW's options.toml
-- [config.how_to_get]; colours: the UI palette and the menus' contrast colour.
INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")

local TEXT = "vrfw_how_to_get_"
local ATLAS, SPRITE = "#/menu/220_img/vrfw_how_to_get/vrfw_how_to_get.g4tx", "vrfw_how_to_get_"
local MAP_FOLDER, MAP_PREFIX = "#/menu/220_img/vrfw_route_map/", "vrfw_"
local FIT = 0.94                     -- the part of its room a text made smaller to fit takes
local STRIP_FOLDER, STRIP_PREFIX = "#/menu/220_img/vrfw_shop_strip/", "vrfw_"
-- The screen whose pictures the chests are, and the plain shapes used without them.
local ART = "chain_board"
local FALLBACK = {icon_chest = {"square", {0.85, 0.6, 0.25}}, icon_schest = {"square", {0.95, 0.75, 0.3}}}
local FALLBACK_ANY = {"square", {1, 1, 1}}
local BLACK = {0, 0, 0}
-- The quads of the item's icon.
local ICON_ITEM, ICON_WAY = 0, 1

local NAMES = {
  numbers = {"screen_w", "screen_h", "fade_frames", "hold_seconds", "dim", "cover_top", "footer_top", "band_fade", "line", "title_scale", "title_bright", "slashes_step",
    "item_name_step", "name_scale", "name_least", "second_scale", "small_scale", "row_dx", "row_dy", "rows_shown", "row_name_scale",
    "row_ghost_scale", "row_ghost_least", "row_strip_dim_alpha", "ring", "ghost_scale", "map_size", "steps_most", "steps_step", "steps_scale", "locked_alpha", "symbol_size", "wide_share",
    "more_w", "road_h", "way_title_scale", "way_title_least", "number_scale", "details_step", "state_fade", "state_scale", "state_least", "bar",
    "unknown_scale", "text_scale", "text_node_x", "text_box", "char_w", "line_h", "least_scale", "priority_dim", "priority_cover",
    "priority_band", "priority_ghost", "priority_row", "priority_part", "priority_mask", "priority_mark", "priority_text",
    "priority_footer"},
  boxes = {"band", "title", "title_text", "slashes", "item", "item_picture", "item_icon", "item_name", "tag", "tag_text", "row",
    "row_type", "row_name", "row_check", "row_ghost", "row_strip", "row_strip_fade", "row_strip_dim", "row_pointer", "counter", "divider", "ghost", "way", "way_picture", "way_icon",
    "crest", "steps", "step_crest", "type", "way_title", "underline", "price", "price_label", "price_name", "number",
    "details", "state", "state_label", "state_text", "state_check"},
  sounds = {"sound_move", "sound_close"},
}

local S = {}
local L, N, Kit, Ptr, Log, Base = nil, nil, nil, nil, nil, nil

local function Menu(cmd, ...)
  return VRFW.host.menu_command(cmd, ...)
end

local function T(name, ...)
  return VRFW.text_fold.fill_template(Kit.text(TEXT .. name), ...)
end

local function ItemName(item)
  return tostring(VRFW.host.command(VRFW.commands.GET_ITEM_PARAM, item, 0) or "")
end

-- The menus' contrast colour, `by` times as bright, else the palette's focus colour.
local function Accent(by)
  local r, g, b = VRFW.ui_palette.contrast()
  if r == nil then
    return "row_focus"
  end
  by = by or 1
  return {math.min(1, r * by), math.min(1, g * by), math.min(1, b * by)}
end

-- ---- what each way says ----

-- The rank row `row` of tile `tile` asks for besides reaching it, as a line; nil for a plain win or chest.
local function Condition(row, tile)
  local rank = string.match(row.how, "^rank:(.+)$")
  if rank ~= nil then
    return T("rank", VRFW.match_rank.label(rank))
  elseif row.how == "chest_a" then
    return T("chest_rank", "A")
  elseif row.how == "chest_s" or tile.kind == "schest" then
    return T("chest_rank", "S")
  end
  return nil
end

local function Rival(name, level)
  if type(level) == "number" and level > 0 then
    return T("rival_level", name, level)
  end
  return name
end

-- The matches and chests of the way to a tile, the last ones that fit: {list = {{n, state, goal, kind}}, before}.
local function ChainSteps(way, done, board, goal)
  local list, n = {}, 0
  for _, t in ipairs(way) do
    local kind = board.tiles[t].kind
    local match = kind == "match"
    n = n + (match and 1 or 0)
    if match or t == goal then
      local state = done[t] == true and "won" or VRFW.chain.open(board, t) and "open" or "closed"
      list[#list + 1] = {n = n, state = state, goal = t == goal, kind = kind}
    end
  end
  local out = {list = {}, before = #list > L.steps_most, after = false}
  for i = math.max(1, #list - L.steps_most + 1), #list do
    out.list[#out.list + 1] = list[i]
  end
  return out, n
end

-- What a row of any kind has once read: `type`, `name`, `title`, `details` = {{label, value}}, `state` = what is missing, or
-- that it can be done now (`now`).
-- What a Taisen Route's row shows, from its board.
local function ReadChain(row)
  local board = VRFW.chain.by_key(row.chain)
  row.name, row.type, row.details = T("chain"), T("chain"), {}
  if board == nil then
    Log("no chain board", row.chain)
    return
  end
  row.title = board.title
  for t, tile in ipairs(board.tiles) do
    if tile.id == row.tile then
      local way, done, left, closed = VRFW.chain.way_to(board, t)
      local match, at = tile.kind == "match", 0
      row.name = match and (tile.rival ~= "" and tile.rival or tile.title) or T("chest")
      row.crest, row.chest = match and tile.emblem or nil, not match and tile.kind or nil
      row.steps, at = ChainSteps(way, done, board, t)
      row.locked = row.locked or closed or #way == 0
      if match then
        row.details = {{T("match"), T("match_of", at, board.matches)}, {T("rival"), Rival(row.name, (VRFW.chain.rival_level(board, t)))}}
      end
      local condition = Condition(row, tile)
      local state = row.locked and T("locked") or left > 0 and T("left", left) or T("reached")
      row.state, row.now = condition ~= nil and condition .. ". " .. state or state, not row.locked and left == 0
      return
    end
  end
  Log("no tile", row.tile, "on the chain board", row.chain)
end

local function ReadChronicle(row)
  row.type, row.name = T("chronicle"), row.name ~= "" and row.name or row.title
  row.details = {}
  if row.saga ~= "" then
    row.details[1] = {T("saga"), row.saga}
  end
  if row.at ~= nil then
    row.details[#row.details + 1] = {T("match"), T("match_of", row.at, row.total)}
  end
  row.details[#row.details + 1] = {T("rival"), Rival(row.name, row.level)}
  local state = row.locked and T("locked") or T("open")
  row.now = not row.locked
  row.state = row.rank ~= nil and T("rank", VRFW.match_rank.label(row.rank)) .. ". " .. state or state
end

local function ReadShop(row)
  row.type, row.title, row.details, row.now = T("shop"), row.name, {}, row.needs == nil
  if #row.costs == 1 then
    row.price = {count = tostring(row.costs[1].count), name = ItemName(row.costs[1].item)}
  else
    for _, cost in ipairs(row.costs) do
      row.details[#row.details + 1] = {T("price"), T("cost", cost.count, ItemName(cost.item))}
    end
  end
  row.state = row.needs ~= nil and VRFW.shop_lock_text.phrase(row.needs[1], row.needs[2], row.needs[3]) or T("buy")
end

-- An achievement with no number to reach is one of the story; a time is not a count that goes up.
local function ReadAchievement(row)
  row.type, row.now = T("achievement"), row.claim == true
  row.name = row.hidden and "???" or type(row.title) == "string" and row.title or Kit.text(row.title)
  row.title = row.name
  row.details = not (row.flag or row.time) and {{T("progress"), T("progress_of", row.progress, row.count)}} or {}
  row.state = row.claim and T("claim") or row.hidden and T("hidden") or row.flag and T("story") or row.time and T("time", row.count) or VRFW.text_fold.fill_template(Kit.text(row.description), row.count)
end

-- The first phase of an online tournament, whose prize by share is for passing it.
local QUALIFIERS = 3
local function ReadTournament(row)
  row.type, row.title, row.now = T("tournament"), row.name, false
  row.details = {{T("phase"), T("phase_" .. row.phase)}}
  local state, place = "tournament_place", nil
  if row.percent > 0 and row.phase == QUALIFIERS then
    state = "tournament_pass"
  elseif row.percent > 0 then
    place = T("best", row.percent)
  elseif row.to == 0 and row.from == 1 then
    state = "tournament_play"
  elseif row.to == 0 then
    place = T("from_place", row.from)
  else
    place = row.from == row.to and tostring(row.from) or T("places", row.from, row.to)
  end
  if place ~= nil then
    row.details[2] = {T("place"), place}
  end
  row.state = T(state)
end

local function ReadMod(row)
  row.type, row.title = tostring(row.type or T("mod")), tostring(row.title or row.name)
  row.state, row.now = tostring(row.state or T(row.locked and "locked" or "open")), not row.locked
  local details = {}
  for _, d in ipairs(type(row.details) == "table" and row.details or {}) do
    details[#details + 1] = {tostring(d[1] or ""), tostring(d[2] or "")}
  end
  row.details = details
end

local READ = {chain = ReadChain, chronicle = ReadChronicle, shop = ReadShop, achievement = ReadAchievement, tournament = ReadTournament,
  mod = ReadMod}

-- Completes row `row` once, when it first shows.
local function Resolve(row)
  if row.read then
    return
  end
  row.read = true
  READ[row.kind](row)
end

local function Load()
  local answer = VRFW.host.command(VRFW.commands.VRFW_HOW_TO_GET_SHOWN)
  if type(answer) ~= "table" or type(answer.rows) ~= "table" then
    Log("nothing was asked: closing")
    return false
  end
  S.item, S.rows, S.sel, S.top = answer.item, answer.rows, 1, 1
  S.name = answer.name ~= "" and answer.name or (S.item ~= 0 and ItemName(S.item) or "")
  S.picture = answer.atlas ~= "" and {atlas = answer.atlas, sprite = answer.sprite, hexagon = answer.hexagon} or nil
  S.layers = type(answer.layers) == "table" and answer.layers or nil
  S.player = type(answer.player) == "table" and answer.player or nil
  return true
end

-- ---- drawing ----

-- Shape `name` of this window's pictures in `colour` (a palette role or {r, g, b}), its middle at `box`, `grow` px bigger.
local function Shape(name, box, priority, alpha, colour, grow)
  Base.sprite(ATLAS, SPRITE .. name, box.x, box.y, box.w + (grow or 0), box.h + (grow or 0), priority, alpha, colour)
end

-- `box` moved by (dx, dy).
local function Moved(box, dx, dy)
  return {x = box.x + dx, y = box.y + dy, w = box.w, h = box.h}
end

-- Plate `name` in `colour`, its fade `side` ("_in" full on the right, "_out" on the left) over it in `other`, `alpha` strong.
local function Plate(name, side, box, colour, other, alpha)
  Shape(name, box, L.priority_row, 1, colour)
  Shape(name .. side, box, L.priority_part, alpha or 1, other)
end

-- Text `text` at `box` {x, middle y, room} (o as Base.text), at once as small as it needs, never under `least`, so it stays in
-- one line while it can.
local function Fitted(text, box, scale, least, o)
  local wide = Base.width(text, scale)
  o.room, o.scale = box.w, wide ~= nil and wide > box.w and math.max(least, scale * box.w * FIT / wide) or scale
  return Base.text(text, box.x, box.y, o)
end

-- The mini-face of the player asked for, in the kit of his team, on face `slot`.
local function Face(slot, box, priority)
  local player, kit = S.player, nil
  if player.uniform ~= 0 then
    kit = {kit = player.uniform, keeper = player.keeper, use_args = true}
  end
  Kit.show(N.face, slot)
  VRFW.face_icon.card(N.face, slot, {card = player.card}, box.x, box.y, box.h, kit)
  Kit.forget(N.face, slot, "pos")      -- face_icon placed it
  Kit.set(N.face, slot, "prio", VRFW.screen_kit.C.SET_PRIO, N.face, slot, priority, true)
  S.faces[slot] = true
end

-- The thing itself on icon quad `slot`: a player's mini-face, an item, the layers of a synergy, a nameplate or a medal (wide
-- ones, with a `width`), or its own picture: centred in `icon`, in `cut` when it is wide or cut to a hexagon.
local function Thing(slot, icon, cut, priority)
  if S.player ~= nil then
    Face(slot, icon, priority)
  elseif S.picture ~= nil then
    local box = S.picture.hexagon and cut or icon
    Base.sprite(S.picture.atlas, S.picture.sprite, box.x, box.y, box.w, box.h, priority)
  elseif S.layers ~= nil then
    for i, layer in ipairs(S.layers) do
      if layer.width ~= nil then
        local wide = cut.w * L.wide_share
        Base.sprite(layer.atlas, layer.sprite, cut.x + layer.x * wide, cut.y, layer.width * wide, layer.height * wide, priority + i - 1)
      else
        local size = i == 1 and 1 or L.symbol_size
        Base.sprite(layer.atlas, layer.sprite, icon.x, icon.y, icon.w * size, icon.h * size, priority + i - 1)
      end
    end
  elseif S.item ~= 0 then
    local C = VRFW.screen_kit.C
    Kit.item_icon(N.icon, slot, S.item, icon.x, icon.y, icon.w, icon.h)
    Kit.set(N.icon, slot, "prio", C.SET_PRIO, N.icon, slot, priority, true)
    S.icons[slot] = true
  end
end

local function Crest(key, x, y, side, priority)
  Base.sprite(VRFW.atlases.EMBLEM_FOLDER .. key .. ".g4tx", key, x, y, side, side, priority)
end

-- One piece of map tile (column, row): its part of the shown rectangle at (left, top), in px of the small map.
local function MapTile(place, column, row, left, top)
  local size, box = L.map_size, L.way
  local x0, y0 = math.max(left, column * size), math.max(top, row * size)
  local x1, y1 = math.min(left + box.w, (column + 1) * size), math.min(top + box.h, (row + 1) * size)
  if x1 <= x0 or y1 <= y0 then
    return
  end
  local name = string.format("%s%s%d%d", MAP_PREFIX, place.name, row, column)
  local atlas = MAP_FOLDER .. name .. ".g4tx"
  if not Kit.texture(atlas) then
    return
  end
  local shown = VRFW.host.command(VRFW.commands.VRFW_SPRITE_WINDOW, VRFW.crc32(atlas), VRFW.crc32(name), x0 - column * size,
    y0 - row * size, x1 - x0, y1 - y0, name)
  if shown == true then
    Base.sprite(atlas, name, box.x - box.w / 2 + (x0 + x1) / 2 - left, box.y - box.h / 2 + (y0 + y1) / 2 - top, x1 - x0, y1 - y0,
      L.priority_part)
  end
end

-- The map round `place`, the place itself under the crest.
local function DrawMap(place)
  local scale, box = L.map_size / place.tile, L.way
  local left = math.floor(place.x * scale - box.w / 2 + 0.5)
  local top = math.floor(place.y * scale - (L.crest.y - box.y) - box.h / 2 + 0.5)
  for row = math.max(0, math.floor(top / L.map_size)), math.min(place.rows - 1, math.floor((top + box.h - 1) / L.map_size)) do
    for column = math.max(0, math.floor(left / L.map_size)), math.min(place.columns - 1, math.floor((left + box.w - 1) / L.map_size)) do
      MapTile(place, column, row, left, top)
    end
  end
  Shape("cover", box, L.priority_mask, 1, "way_band", L.line)
end

local function DrawWay(row)
  Shape("hexagon", L.way, L.priority_row, 1, "way_row")
  if row.place ~= nil then
    DrawMap(row.place)
  end
  Shape("edge", L.way, L.priority_mark, 1, Accent(), L.line)
  if type(row.crest) == "string" and row.crest ~= "" then
    Crest(row.crest, L.crest.x, L.crest.y, L.crest.w, L.priority_mark)
  elseif row.chest ~= nil then
    Base.plate(row.chest == "chest" and "icon_chest" or "icon_schest", L.crest.x, L.crest.y, L.crest.w, L.crest.h, L.priority_mark)
  elseif type(row.atlas) == "string" and row.atlas ~= "" then
    Base.sprite(row.atlas, row.sprite, L.way_icon.x, L.way_icon.y, L.way_icon.w, L.way_icon.h, L.priority_mark)
  else
    Thing(ICON_WAY, L.way_icon, L.way_picture, L.priority_part)
  end
end

-- The matches round the one that gives the item: the won ones light with a green number, the closed ones dimmed.
local function DrawSteps(steps)
  local count, box = #steps.list, L.steps
  local first = box.x - (count - 1) / 2 * L.steps_step
  local from, to = first - (steps.before and L.more_w or 0), first + (count - 1) * L.steps_step + (steps.after and L.more_w or 0)
  if to > from then
    Base.shape("square", "list_ink_off", (from + to) / 2, box.y, to - from, L.road_h, L.priority_row)
  end
  for i, step in ipairs(steps.list) do
    local x = first + (i - 1) * L.steps_step
    local at = {x = x, y = box.y, w = box.w, h = box.h}
    local inside = {x = x, y = box.y, w = box.w - 2 * L.ring, h = box.h - 2 * L.ring}
    if step.goal then
      Shape("small", at, L.priority_part, 1, Accent())
      Shape("small", inside, L.priority_mask, 1, "way_row")
    elseif step.state == "won" then
      Shape("small", at, L.priority_part, 1, "way_focus_end")
    else
      Shape("small", at, L.priority_part, 1, "way_band")
      Shape("small", at, L.priority_mask, step.state == "open" and 1 or L.locked_alpha, "way_row_end")
    end
    local crest = step.goal and S.rows[S.sel].crest or nil
    if type(crest) == "string" and crest ~= "" then
      Crest(crest, x, box.y, L.step_crest.w, L.priority_mark)
    elseif step.kind == nil or step.kind == "match" then
      Base.text(tostring(step.n), x, box.y, {align = "centre", room = box.w, scale = L.steps_scale,
        role = step.state == "won" and "way_focus_ink" or step.goal and "list_ink" or "list_ink_off"})
    else
      Base.plate(step.kind == "chest" and "icon_chest" or "icon_schest", x, box.y, L.step_crest.w, L.step_crest.h, L.priority_mark)
    end
  end
end

-- The one price of a shop: what is paid at the left, how much of it in big at the right.
local function DrawPrice(price)
  Plate("plate", "_in", L.price, "way_row", "way_price_end")
  Base.text(T("price"), L.price_label.x, L.price_label.y, {room = L.price_label.w, scale = L.small_scale, role = "list_ink_off"})
  local wide = Base.text(price.count, L.number.x, L.number.y, {align = "right", room = L.number.w, scale = L.number_scale,
    role = "way_number"})
  Base.text(price.name, L.price_name.x, L.price_name.y, {room = L.price_name.w - wide, scale = L.second_scale, role = "list_ink"})
end

local function DrawLines(details)
  local box, y = L.details, L.details.y
  for i, detail in ipairs(details) do
    if i > 1 then
      Base.box("way_row_end", box.x, y - L.details_step / 2, box.w, 1, L.priority_row)
    end
    local wide = Base.text(detail[1], box.x, y, {room = box.w / 3, scale = L.small_scale, role = "list_ink_off"})
    Base.text(detail[2], box.x + box.w, y, {align = "right", room = box.w - wide - L.bar, scale = L.second_scale, role = "list_ink"})
    y = y + L.details_step
  end
end

local function DrawDetails(row)
  Base.text(VRFW.text_fold.upper(row.type), L.type.x, L.type.y, {room = L.type.w, scale = L.small_scale, role = "list_section"})
  Fitted(row.title or row.name, L.way_title, L.way_title_scale, L.way_title_least, {lines = 2, role = "list_ink"})
  Shape("fade_out", L.underline, L.priority_row, 1, Accent())
  if row.price ~= nil then
    DrawPrice(row.price)
  else
    DrawLines(row.details)
  end
  local text, shift = L.state_text, 0
  Shape("plate", Moved(L.state, -L.bar, 0), L.priority_ghost, 1, row.now and "list_focus" or Accent())
  Plate("plate", "_out", L.state, row.now and "way_focus_row" or "way_row", row.now and "way_focus_end" or "way_row_end", L.state_fade)
  if row.now then
    local check = L.state_check
    shift = check.x + L.ring
    Shape("check", {x = text.x + check.x / 2, y = text.y, w = check.x, h = check.y}, L.priority_mark, 1, "list_focus")
  end
  Base.text(T("state"), L.state_label.x, L.state_label.y, {room = L.state_label.w, scale = L.small_scale,
    role = row.now and "way_focus_ink" or "list_section"})
  Fitted(row.state, {x = text.x + shift, y = text.y, w = text.w - shift}, L.state_scale, L.state_least, {lines = 3, role = "list_ink"})
end

-- Whether Accept goes to the shop of row `row`: one with a bar on the Market, while no shop is open
-- below and the menu that asked can open it.
local function CanGo(row)
  return S.may_go and row ~= nil and row.kind == "shop" and VRFW.shop_lock.on_market(row.shop)
    and not VRFW.opened_menu.shown(VRFW.crc32(VRFW.shop_redirect.SHOP_SCREEN))
end

-- The footer: this window's own keys, over its cover. The cover hides the footer of the menus below, the return arrow too:
-- «Close» names its key. Written again only when its prompts change.
local function UpdateButtonGuide()
  local go = CanGo(S.rows[S.sel])
  if S.guide == go then
    return
  end
  S.guide = go
  local keys, prompts = VRFW.menu_keys, {}
  if go then
    prompts[1] = {text = VRFW.crc32(TEXT .. "go"), icon = keys.GLYPH_ENTER, command = VRFW.crc32("CMD_ENTER")}
  end
  if #S.rows > 1 then
    prompts[#prompts + 1] = {text = VRFW.crc32(TEXT .. "other"), icon = keys.GLYPH_FUNCR1, command = VRFW.crc32("CMD_FUNCR1")}
  end
  prompts[#prompts + 1] = {text = VRFW.crc32(TEXT .. "close"), icon = keys.GLYPH_BACK, command = VRFW.crc32("CMD_BACK")}
  VRFW.footer_prompts.set("vrfw_how_to_get_menu", N.menu, prompts, {guide = N.button_guide})
  VRFW.bottom_bars.raise({N.button_guide, N.button}, L.priority_footer)
end

local function Select(i)
  if S.rows[i] == nil or i == S.sel then
    return
  end
  S.sel = i
  S.top = math.max(math.min(S.top, i), i - L.rows_shown + 1)
  VRFW.host.command(VRFW.commands.SND_PLAY_SE, L.sound_move)
  UpdateButtonGuide()
  S.draw()
end

-- The plate of a list row at `box`. A shop's holds its banner at the right, which fades into the plate `colour` under the
-- name and is darkened under the tick; any other fades into its second colour.
local function RowPlate(row, box, colour, other)
  if row.kind ~= "shop" or row.banner == "" then
    Plate("row", "_in", box, colour, other)
    return false
  end
  Shape("row", box, L.priority_row, 1, colour)
  local strip, at = STRIP_PREFIX .. string.gsub(row.banner, "%.g4tx$", ""), Moved(L.row_strip, box.x, box.y)
  Base.sprite(STRIP_FOLDER .. strip .. ".g4tx", strip, at.x, at.y, at.w, at.h, L.priority_part, row.now and 1 or L.locked_alpha)
  Shape("fade_out", Moved(L.row_strip_fade, box.x, box.y), L.priority_mask, 1, colour)
  if row.now then
    Shape("check_shade", Moved(L.row_strip_dim, box.x, box.y), L.priority_mask, L.row_strip_dim_alpha, BLACK)
  end
  return true
end

-- Row `i` of the list at its place `at` (0 = the first shown).
local function DrawRow(i, at)
  local row, focused = S.rows[i], i == S.sel
  local box = Moved(L.row, at * L.row_dx, at * L.row_dy)
  Resolve(row)
  local banner = RowPlate(row, box, focused and "way_focus_row" or "way_row", focused and "way_focus_end" or "way_row_end")
  if focused then
    Shape("row_frame", box, L.priority_mark, 1, "list_focus")
    Shape("pointer", Moved(L.row_pointer, box.x, box.y), L.priority_mark, 1, "list_focus")
  end
  if row.now then
    Shape("check", Moved(L.row_check, box.x, box.y), L.priority_mark, 1, "list_ink")
  end
  local kind, name, ghost = Moved(L.row_type, box.x, box.y), Moved(L.row_name, box.x, box.y), Moved(L.row_ghost, box.x, box.y)
  Base.text(row.type, kind.x, kind.y, {room = kind.w, scale = L.small_scale, role = focused and "way_focus_ink" or "list_section"})
  local wide = Fitted(row.name, name, L.row_name_scale, L.small_scale, {role = (row.now or focused) and "list_ink" or "list_ink_off"})
  -- the ghost word takes what the name leaves, and is left out when that is too little to read or a banner is there
  local least = ghost.w * L.row_ghost_least
  ghost.w = math.min(ghost.w, ghost.x - name.x - wide - 2 * L.bar)
  if not banner and ghost.w >= least then
    Fitted(VRFW.text_fold.upper(row.type), ghost, L.row_ghost_scale, 0, {align = "right", priority = L.priority_mask,
      role = focused and "way_focus_ghost" or "way_row_ghost"})
  end
  Base.zone("way" .. i, box.x - box.w / 2, box.y - box.h / 2, box.w, box.h, nil, function() Select(i) end)
end

local function DrawList()
  for i = S.top, math.min(#S.rows, S.top + L.rows_shown - 1) do
    DrawRow(i, i - S.top)
  end
  if #S.rows > L.rows_shown then
    Base.text(T("ways") .. " " .. T("progress_of", S.sel, #S.rows), L.counter.x, L.counter.y, {align = "centre", room = L.counter.w,
      scale = L.small_scale, role = "list_ink_off"})
  end
end

-- The cover, the strip across the screen and the window's title.
local function DrawFrame()
  local wide, high = VRFW.screen_space.cover()
  local left, middle, band = (L.screen_w - wide) / 2, L.screen_h / 2, L.band
  local bottom = middle + high / 2
  Base.shape("square", BLACK, L.screen_w / 2, middle, wide, high, L.priority_dim, L.dim)
  Base.box("way_cover", left, L.cover_top, wide, band.x - L.cover_top, L.priority_cover)
  Base.box("way_cover", left, band.y, wide, L.footer_top - band.y, L.priority_cover)
  Base.box("way_row", left, L.footer_top, wide, bottom - L.footer_top, L.priority_cover)
  local top, height = band.x, band.y - band.x
  Base.box("way_band", left, top, wide, height, L.priority_cover)
  local fade = {x = left + L.band_fade / 2, y = top + height / 2, w = L.band_fade, h = height}
  Shape("fade_out", fade, L.priority_band, 1, "way_band_end")
  Shape("fade_in", Moved(fade, wide - L.band_fade, 0), L.priority_band, 1, "way_band_end")
  Base.box(Accent(), left, top, wide, L.line, L.priority_ghost)
  Base.box(Accent(), left, band.y - L.line, wide, L.line, L.priority_ghost)
  local title = Accent(L.title_bright)
  Plate("title", "_out", L.title, "way_price_end", title)
  Shape("slash", L.slashes, L.priority_row, 1, title)
  Shape("slash", Moved(L.slashes, -L.slashes_step, 0), L.priority_row, 1, title)
  Base.text(T("title"), L.title_text.x, L.title_text.y, {room = L.title_text.w, scale = L.title_scale, role = "list_ink"})
  Shape("divider", L.divider, L.priority_mark, 1, Accent())
end

-- The item, its name (what follows name_split in a line of its own) and that the player does not have it.
local function DrawItem()
  Shape("hexagon", L.item, L.priority_row, 1, Accent())
  Shape("hexagon", L.item, L.priority_part, 1, "way_row", -2 * L.ring)
  Thing(ICON_ITEM, L.item_icon, L.item_picture, L.priority_mark)
  local from, to = string.find(S.name, S.name_split, 1, true)
  if from ~= nil then
    local first = Moved(L.item_name, 0, -L.item_name_step / 2)
    Fitted(string.sub(S.name, 1, from - 1), first, L.name_scale, L.name_least, {role = "list_ink"})
    Fitted(string.sub(S.name, to + 1), Moved(first, 0, L.item_name_step), L.second_scale, L.small_scale, {role = "list_section"})
  else
    Fitted(S.name, L.item_name, L.name_scale, L.name_least, {lines = 2, role = "list_ink"})
  end
  Shape("tag", Moved(L.tag, -L.bar, 0), L.priority_row, 1, "list_off")
  Shape("tag", L.tag, L.priority_part, 1, "way_missing")
  Base.text(T("missing"), L.tag_text.x, L.tag_text.y, {room = L.tag_text.w, scale = L.small_scale, role = "way_missing_ink"})
end

local function DrawNow()
  Base.begin()
  S.icons, S.faces = {}, {}
  DrawFrame()
  DrawItem()
  DrawList()
  local row = S.rows[S.sel]
  if row ~= nil then
    if row.place == nil then          -- the map's cover would cut the word
      Fitted(VRFW.text_fold.upper(row.type), L.ghost, L.ghost_scale, 0, {priority = L.priority_ghost, role = "way_ghost"})
    end
    DrawWay(row)
    if row.steps ~= nil and #row.steps.list > 0 then
      DrawSteps(row.steps)
    end
    DrawDetails(row)
  else
    Shape("hexagon", L.way, L.priority_row, 1, "way_row")
    Shape("edge", L.way, L.priority_mark, 1, Accent(), L.line)
    Base.text("?", L.way.x, L.way.y, {align = "centre", room = L.way.w, scale = L.unknown_scale, role = "list_ink_off"})
    Base.text(T("unknown"), L.type.x, L.way.y, {room = L.type.w, lines = 6, role = "list_ink"})
  end
  Base.finish()
  for slot = ICON_ITEM, ICON_WAY do
    if not S.icons[slot] then
      Kit.hide_off_screen(N.icon, slot)
    end
    if not S.faces[slot] then
      Kit.hide_off_screen(N.face, slot)
      VRFW.face_icon.forget(N.face, slot)
    end
  end
  Menu(VRFW.commands.SET_LAYER_VISIBLE, N.cursor, 0, false)
  Menu(VRFW.commands.SET_LAYER_VISIBLE, N.guide_line, 0, false)
end

-- Draws the window; a draw that fails is logged and closes it on the next frame (Step).
local function Draw()
  Base.safe_draw(DrawNow, Log, function() S.ready, S.lost = false, true end)
end

local function Close()
  if S.ready then
    VRFW.host.command(VRFW.commands.SND_PLAY_SE, L.sound_close)
    S.ready = false
    Base.fade_out(function() S.lost = true end)
  end
end

-- ---- the screen's callbacks ----

function OnInit()
  Log = VRFW.logger.new("how_to_get")
  S = {rows = {}, sel = 1, top = 1, icons = {}, faces = {}, ready = false, lost = false, draw = Draw}
  L = VRFW.list_screen.layout("VRFW", "how_to_get.", NAMES)
  S.name_split = VRFW.host.config("VRFW", "how_to_get.name_split", "string")
  Base = VRFW.list_screen.new({plate = "vrfw_how_to_get_plate", text = "vrfw_how_to_get_text"})
  N = Base.names()
  N.menu, N.icon = VRFW.crc32("vrfw_how_to_get_menu"), VRFW.crc32("vrfw_how_to_get_icon")
  N.face = VRFW.crc32("vrfw_how_to_get_face")
  VRFW.face_icon.forget(N.face)        -- so do its faces
  N.before, N.next = VRFW.crc32("VRFW.how_to_get_before"), VRFW.crc32("VRFW.how_to_get_next")
  if Kit ~= nil then
    Kit.reset()           -- an earlier opening's paints go with its kit
  end
  Kit = VRFW.screen_kit.new({log = Log, art = VRFW.screen_art.get(ART), fallback = FALLBACK, fallback_any = FALLBACK_ANY,
    redraw = function()
      if S.ready then
        Draw()
      end
    end})
  Ptr = Kit.pointer()
  Base.start(Kit, L)
  Base.use_fade({frames = L.fade_frames, hold_seconds = L.hold_seconds, icons = {N.icon, N.face}, on_in = UpdateButtonGuide})
  S.may_go = VRFW.param.take(VRFW.how_to_get.MAY_GO) == 1
  S.lost = not Load()
end

function OnSetupLayer(layer, idx)
  Kit.forget()
  if layer == N.header then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, N.header, 0, false)
    local why = Base.open_pools()
    if why ~= nil then
      Log("open:", why, ": closing")
      S.lost = true
    end
    for _, pool in ipairs({N.icon, N.face}) do
      for i = 0, VRFW.host.layers.count(pool) - 1 do
        Menu(VRFW.commands.OPEN_LAYER, pool, i)
      end
    end
  elseif layer == N.icon or layer == N.face then
    Kit.hide_off_screen(layer, idx)
  elseif Base.setup_layer(layer, idx) then
    return
  elseif layer == N.background or layer == N.guide_line then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, 0, false)
  end
end

function OnOpenLayer(layer, idx)
  Kit.forget()
  if Base.is_anchor_open(layer, idx) then
    Base.open_anchor()
    Menu(VRFW.commands.SET_LAYER_VISIBLE, N.background, 0, false)
    Menu(VRFW.commands.SET_LAYER_VISIBLE, N.header, 0, false)
    if S.lost then
      return
    end
    S.guide = nil
    Draw()
    Base.ready(Ptr)
    S.ready = not S.lost
  elseif layer == N.header or layer == N.background or layer == N.guide_line then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, 0, false)
  end
end

-- Accept closes, and first names the row's shop when the player can enter it: the menu that asked opens it
-- (073_how_to_get.lua). A click is handled by the box under the pointer (Step).
local function Accept()
  if S.ready then
    Kit.key_reported("ENTER")
    if not Ptr.owns() then
      local row = S.rows[S.sel]
      if CanGo(row) then
        VRFW.param.set_u32(VRFW.how_to_get.GO, row.shop)
      end
      Close()
    end
  end
end

function OnDecideFocus()
  Accept()
end

function OnEnter(layer)
  if Base.is_footer(layer) then
    return 1
  end
  Accept()
end

function OnFunction(a1, a2)
  local by = (a1 == N.before or a2 == N.before) and -1 or (a1 == N.next or a2 == N.next) and 1 or nil
  if S.ready and by ~= nil and #S.rows > 1 then
    Ptr.key_step()
    Select((S.sel - 1 + by) % #S.rows + 1)
  end
  return 1
end

function OnBack()
  Close()
  return 1
end

-- frame-calls: the pointer only (VRFW.pointer asks the game in a frame with input news), and the opacities during the
-- few frames of a fade; nothing is drawn or read here.
function Step()
  Base.step_fade(S.ready)
  if S.lost then
    S.lost = false
    Base.release()
    VRFW.host.command(VRFW.commands.CLOSE_MENU_OBJECT, N.menu)
  elseif S.ready then
    local step = Base.point()
    if step ~= nil then
      Select(S.sel + step)
    end
  end
end
