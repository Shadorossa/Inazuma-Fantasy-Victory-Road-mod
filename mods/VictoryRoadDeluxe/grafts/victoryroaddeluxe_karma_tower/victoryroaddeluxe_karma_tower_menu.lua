-- victoryroaddeluxe_karma_tower_menu (plain Lua 5.2 source): the Tower of Karma screen (docs/mods/victoryroaddeluxe-game-modes.md), the root of
-- the mode's own scene: the «Game modes» card resets straight into it (start = root_menu), as the game's own mode
-- buttons open theirs, and so does the way back of a floor's match (helpers: VictoryRoadDeluxe.KarmaTower,
-- Modes/KarmaTower/all_scripts/karma_tower.lua). Left, the shown tower's star as a 3D model card, his whole
-- body inside the star box (his base look until the tower's reward is paid, then the special one). The screen's own
-- actions (Team roster, Bag, Shop, Help: the game's own menus, opened as its top menus open them) stand centred in the
-- shortcut bar of the header (VRFW.top_bar.screen_actions, docs/framework/top-bar.md §19). Top right, one tab line:
-- the formats' icon-only tabs with L2 / R2, then the shown format's groups with LB / RB.
-- Two pages under the tabs. The towers page: the focused entry as a large card (its picture, title, name, the progress
-- squares and the cleared counter; a tower whose week has not opened yet: the days left), its group's other towers and
-- coming towers («coming soon», locked) as small cards under it. The floors page (Accept on an open tower): the section
-- bar, the tower's floors as wide cards, top floor first, beside the tower's column of nodes (cleared, current, locked),
-- scrolled with the focus when the tower has more floors than fit (a scroll bar shows where). Under both pages, the
-- rewards tab (a format whose `page` is "rewards"): the towers' rewards as a battle pass, a page of steps at a time,
-- one per tower, each claimed there with Accept once its tower is cleared. Accept plays the
-- focused floor (a story floor its story sequence: its talks, its match, its reward, the match's way back playing the
-- rest of it; a tile floor its match), Y shows its squad, Back goes from the floors to the towers, and from the towers out of the mode once the star model is freed (the game resets back into the «Game
-- modes» scene). Layers: Modes/KarmaTower/Menus/karma_tower.toml; layout and art:
-- [config.karma_tower.screen].
INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")

local SCREEN = "victoryroaddeluxe_karma_tower_menu"
local MENU = @crc:victoryroaddeluxe_karma_tower_menu@
local L = {
  row = @crc:save01_02_list_item@,                 -- the input anchor (one instance, off screen)
  retail_background = @crc:mainmenu90_00_background@,
  header = @crc:mainmenu90_01_header@, header_text = @crc:_text_sub_title02@,
  guide_line = @crc:mainmenu90_05_content_guide_line01@, guide_text = @crc:_text_guide01@,
  cursor = @crc:cmn05_01_cursor@, button_guide = @crc:mainmenu01_06_base_button_guide@,
  backdrop = @crc:victoryroaddeluxe_karma_tower_backdrop@, floor_background = @crc:victoryroaddeluxe_karma_tower_floor_background@,
  star = 0,                                        -- the first star layer, set by OpenStarPool (StarPoolSize layers)
  plate = @crc:victoryroaddeluxe_karma_tower_plate@, glow = @crc:victoryroaddeluxe_karma_tower_glow@,
  card = @crc:victoryroaddeluxe_karma_tower_card@, node = @crc:victoryroaddeluxe_karma_tower_node@,
  art = @crc:victoryroaddeluxe_karma_tower_art@, shade = @crc:victoryroaddeluxe_karma_tower_shade@,
  icon = @crc:victoryroaddeluxe_karma_tower_icon@, mark = @crc:victoryroaddeluxe_karma_tower_mark@,
  text = @crc:victoryroaddeluxe_karma_tower_text@, face = @crc:victoryroaddeluxe_karma_tower_face@,
}
local L_KEY_GUIDES = {[@crc:mainmenu01_07_button_guide@] = true, [@crc:mainmenu01_10_return_arrow_button_guide@] = true}
-- The instance counts of Interface/Menus/karma_tower.toml, the pools every draw fills from the first instance on.
local INSTANCES = {[L.plate] = 20, [L.glow] = 2, [L.card] = 10, [L.node] = 17, [L.art] = 8, [L.shade] = 5,
  [L.icon] = 26, [L.mark] = 24, [L.text] = 56}
local CARD_LIMIT = 5            -- the most cards a page draws (the art and shade pools hold one each)
-- The star layers (Interface/Menus/karma_tower.toml victoryroaddeluxe_karma_tower_star_01 ...): one model each, so the stars of the shown
-- format stay loaded and hidden and a switch only shows another one. How many the pool takes: StarPoolSize.
local STAR_LAYER = "victoryroaddeluxe_karma_tower_star_%02d"
-- The list item's plates, icons and texts: hidden on the anchor and the text lines (a text line shows its `on` text).
local ROW_MESHES = {@crc:_list_base_s01_on@, @crc:_list_base_s01_off@, @crc:_list_base_s01_ol@, @crc:_list_base_s01_ok@,
  @crc:_list_icon_dmy_s01_on@, @crc:_list_icon_dmy_s01_off@, @crc:_list_icon_dmy_s01_ok@}
local TEXT_ON, TEXT_OFF = @crc:_text_list01_on@, @crc:_text_list01_off@
local CURSOR_LOCATOR = @crc:cursor@
-- The header as the game's own screens set it up (the modes scene's): one title on the bar, the framework's mode plate.
local HEADER = {
  atlas = "#/menu/100_mainmenu/mainmenu90/mainmenu90_01/<LG>/mainmenu90_01.g4tx",
  title = @crc:_header_gtxt_title02_01@, main_icon = @crc:icon_header_main_dmy01@, sub_icon = @crc:icon_header_sub_dmy01@,
  mode_base = @crc:mode_base01@, main_icon_node = @crc:_icon_header_main_dmy01@, sub_icon_node = @crc:_icon_header_sub_dmy01@,
  mode_base_node = @crc:_mode_base_dmy01@, mode_plate = @crc:mode_base07@,
  sub_titles = {@crc:_text_sub_title01@, @crc:_text_sub_title02@, @crc:_text_sub_title03@},
  kind = 3586861540,                            -- the header kind the game's save screen gives UpdateHeader
}
local SE = {move = @crc:sy0000@, decide = @crc:sy0010@, back = @crc:sy0006@, buzzer = @crc:sy0003@}
local CMD = {position = @crc:CMND_SET_LAYER_LOCAL_POS@, visible = @crc:CMND_SET_LAYER_VISIBLE@,
  text = @crc:CMND_SET_MENU_TEXT_STRING@, text_visible = @crc:CMND_SET_MENU_TEXT_VISIBLE@,
  mesh_visible = @crc:CMND_SET_MESH_VISIBLE@, attach_trace = @crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@,
  open_layer = @crc:CMND_OPEN_LAYER@}
-- the OnFunction ids of the anchor's keys (Interface/Menus/karma_tower.toml)
local FN = {accept = @crc:victoryroaddeluxe_karma_tower_accept@, left = @crc:victoryroaddeluxe_karma_tower_left@,
  right = @crc:victoryroaddeluxe_karma_tower_right@, up = @crc:victoryroaddeluxe_karma_tower_up@,
  down = @crc:victoryroaddeluxe_karma_tower_down@, previous = @crc:victoryroaddeluxe_karma_tower_format_previous@,
  next = @crc:victoryroaddeluxe_karma_tower_format_next@, squad = @crc:victoryroaddeluxe_karma_tower_squad@,
  group_previous = @crc:victoryroaddeluxe_karma_tower_group_previous@, group_next = @crc:victoryroaddeluxe_karma_tower_group_next@}
local KEY = {enter = @crc:CMD_ENTER@, squad = @crc:CMD_FUNC3@, next = @crc:CMD_FUNCR2@, group_next = @crc:CMD_FUNCR1@}
local T = {title = @crc:VictoryRoadDeluxe.KarmaTower.Title@, section = @crc:VictoryRoadDeluxe.KarmaTower.Section@,
  section_one = @crc:VictoryRoadDeluxe.KarmaTower.SectionOneFloor@,
  counter = @crc:VictoryRoadDeluxe.KarmaTower.Counter@, play = @crc:VictoryRoadDeluxe.KarmaTower.PlayFloor@,
  squad = @crc:VictoryRoadDeluxe.KarmaTower.ViewSquad@, formats = @crc:VictoryRoadDeluxe.KarmaTower.Formats@,
  open = @crc:VictoryRoadDeluxe.KarmaTower.OpenTower@, soon = @crc:VictoryRoadDeluxe.KarmaTower.ComingSoon@,
  floor = @crc:VictoryRoadDeluxe.KarmaTower.FloorNumber@, hidden = @crc:VictoryRoadDeluxe.KarmaTower.FloorHidden@,
  locked = @crc:VictoryRoadDeluxe.KarmaTower.FloorLocked@, replay = @crc:VictoryRoadDeluxe.KarmaTower.FloorReplay@,
  level = @crc:VictoryRoadDeluxe.KarmaTower.SquadLevel@,
  pass_title = @crc:VictoryRoadDeluxe.KarmaTower.PassTitle@, pass_count = @crc:VictoryRoadDeluxe.KarmaTower.PassClaimedCount@,
  pass_claim = @crc:VictoryRoadDeluxe.KarmaTower.PassClaim@, pass_claimed = @crc:VictoryRoadDeluxe.KarmaTower.PassClaimed@,
  pass_locked = @crc:VictoryRoadDeluxe.KarmaTower.PassLocked@, pass_reward = @crc:VictoryRoadDeluxe.KarmaTower.PassReward@,
  pass_hint_claim = @crc:VictoryRoadDeluxe.KarmaTower.PassHintClaim@,
  pass_hint_locked = @crc:VictoryRoadDeluxe.KarmaTower.PassHintLocked@,
  pass_hint_claimed = @crc:VictoryRoadDeluxe.KarmaTower.PassHintClaimed@,
  pass_claim_prompt = @crc:VictoryRoadDeluxe.KarmaTower.PassClaimPrompt@, pass_page = @crc:VictoryRoadDeluxe.KarmaTower.PassPage@,
  sources = @crc:VictoryRoadDeluxe.KarmaTower.Sources@}
-- the [config.karma_tower.screen] keys the screen needs
local LAYOUT_KEYS = {"star_box", "star_centre", "star_clips", "star_pool_cap",
  "rail_buttons", "tab_row", "tab_pitch", "tab_icon_shown", "tab_icon",
  "tab_alpha", "tab_bar_size", "tab_bar_drop", "tab_lock_size", "tab_lock_offset", "tab_limit", "prompt_x",
  "group_prompt_x",
  "group_row", "group_pitch", "group_icon_shown", "group_icon", "group_bar_drop",
  "featured_box", "art_inset", "featured_title", "featured_name", "featured_counter", "pips_first", "pip_size",
  "pip_pitch", "pip_limit", "grid_first", "grid_size", "grid_pitch", "grid_columns", "grid_rows", "grid_art_width",
  "grid_title", "grid_line", "section_box", "section_margin", "counter_width", "floor_first", "floor_size",
  "floor_pitch", "floors_shown", "floor_art_share", "floor_text_share", "floor_lines", "floor_crest_size",
  "floor_crest_offset", "node_x", "node_size", "node_number_dx", "spine_width", "scroll_box", "scroll_thumb_least",
  "pass_steps_per_page", "pass_title", "pass_count_x", "pass_first", "pass_size", "pass_pitch", "pass_art_height",
  "pass_lines", "pass_reward_icon", "pass_reward_lines", "pass_band_height", "pass_mark_size", "pass_track_y",
  "pass_node_size", "pass_page", "pass_detail_box", "pass_detail_lines", "pass_face", "text_large", "text_title", "text_small", "text_offset",
  "text_margin", "text_unit_px",
  "cursor_offset", "glow_margin", "glow_alpha", "lock_size", "lock_size_small", "colour_plate", "colour_card",
  "colour_card_locked", "colour_focus", "colour_locked", "colour_silhouette", "colour_shade", "colour_node_cleared",
  "colour_node_current", "colour_node_locked", "colour_spine", "colour_spine_dim", "colour_pip", "colour_pip_off",
  "colour_scroll", "colour_scroll_thumb", "colour_floor_locked", "lock", "cleared",
  "fade", "reward_kind", "rail"}
local WHITE = {1, 1, 1}
local PAGE = {towers = "towers", floors = "floors"}
-- pointer zones: 1.. the cards (an entry's or a shown floor row's number), then the tabs, the group tabs
local ZONE = {tab = 100, group = 150}
local WAIT = {
  close_frames = 120,           -- a star model still not freed after this many frames: the screen goes on anyway
  redraw_frames = 10,           -- while a picture loads, the screen is drawn again this often
}
-- The fade-in of the scene's root: a few frames after the star's model view opens, or at the limit without it; `time`
-- is also the fade-out of Back (the star stays shown under it).
local ROOT_FADE = {settle_frames = 4, limit_frames = 90, time = 0.3}

local Log, Kit, Star, Tower
local layout = nil          -- [config.karma_tower.screen]; nil when a key is missing (the screen closes)
local towers = {}           -- the declared towers, in order
local formats = {}          -- the formats (tabs), each {id, icon, entries = {{tower = k} or {upcoming = record}}}
local views = {}            -- tower index -> its shown state (VictoryRoadDeluxe.KarmaTower.view), read when it is shown
local rail = {}             -- the screen's own actions ([config.karma_tower.screen] rail_buttons, each rail.<key>)
-- what the screen shows: the page, the format, its group, the focused entry of the group (the large card), the shown
-- tower (the floors page and the star), its focused floor, the first floor row shown and the focused pass step
-- (1-based)
local shown = {page = PAGE.towers, format = 1, group = 1, entry = 1, tower = 1, floor = 1, floor_top = 1, step = 1}
local pass = {}             -- the rewards pass's steps in order, each {tower = k, group = its group} (PassSteps)
local PASS_PAGE = "rewards" -- a format's `page` that shows the pass instead of towers
-- closing: the screen fades out, then the star model is freed (fading = the fade-out still runs)
local state = {ready = false, closing = false, fading = false, close_frames = 0, redraw_frames = 0, dirty = false}
local zones = {}
local over_screen = nil     -- the coroutine shown over the screen: the rival squad, an action's menu or a floor's play
local fade = {pending = false, at = nil, frame = 0}

-- ---- reading -------------------------------------------------------------------------------------------------------

-- the layout of [config.karma_tower.screen], or nil (logged) when a key is missing
local function ReadLayout(read)
  for _, key in ipairs(LAYOUT_KEYS) do
    if read[key] == nil then
      Log.warn("VictoryRoadDeluxe Parts/KarmaTower/options.toml [config.karma_tower.screen] has no", key, ": the screen closes")
      return nil
    end
  end
  return read
end

-- the screen's own actions in rail_buttons order (the shortcut bar shows them); one missing its menu or icon is left
-- out (logged)
local function ReadRail()
  local out = {}
  for _, key in ipairs(layout.rail_buttons) do
    local b = layout.rail[key]
    if type(b) == "table" and type(b.menu) == "string" and type(b.icon) == "string" then
      out[#out + 1] = {key = key, menu = b.menu, icon = b.icon,
        header_type = tonumber(b.header_type) or 0, header_title = tonumber(b.header_title) or 0,
        params = type(b.params) == "table" and b.params or {}, help_closer = b.help_closer == true}
    else
      Log.warn("[config.karma_tower.screen.rail." .. tostring(key) .. "] needs menu and icon: left out")
    end
  end
  return out
end

local function NewGroup(id, icon, title)
  return {id = id, icon = icon, title = title or "", towers = {}, upcoming = {}, entries = {}}
end

-- the group of format `f` named `id` (an empty or unknown one: the format's first group)
local function GroupOf(f, id)
  return f.by_group[id or ""] or f.groups[1]
end

-- the formats, each with its groups (sub-tabs) and their entries: a tower under its format and group (an empty or
-- unknown one: the first), then the group's coming towers; a format declaring no group has one unnamed group (no
-- sub-tab row); with no format declared, one tab holds every tower
local function ReadFormats(read)
  local out, by_id = {}, {}
  for _, f in ipairs(read.formats) do
    out[#out + 1] = {id = f.id, icon = f.icon, page = f.page or "", groups = {}, by_group = {}}
    by_id[f.id] = out[#out]
  end
  if #out == 0 then
    out[1] = {id = "", icon = "", groups = {}, by_group = {}}
  end
  for _, g in ipairs(read.groups) do
    local f = by_id[g.format]
    if f ~= nil then
      f.groups[#f.groups + 1] = NewGroup(g.id, g.icon, g.title)
      f.by_group[g.id] = f.groups[#f.groups]
    else
      Log.warn("group", g.id, "of unknown format", g.format, ": left out")
    end
  end
  for _, f in ipairs(out) do
    if #f.groups == 0 then
      f.groups[1] = NewGroup("", "")
    end
  end
  for k, tower in ipairs(towers) do
    local g = GroupOf(by_id[tower.format or ""] or out[1], tower.group)
    g.towers[#g.towers + 1] = {tower = k}
  end
  for _, u in ipairs(read.upcoming) do
    local f = by_id[u.format]
    if f ~= nil then
      local g = GroupOf(f, u.group)
      g.upcoming[#g.upcoming + 1] = {upcoming = u}
    else
      Log.warn("coming tower", u.title, "of unknown format", u.format, ": left out")
    end
  end
  for _, f in ipairs(out) do
    for _, g in ipairs(f.groups) do
      for _, list in ipairs({g.towers, g.upcoming}) do
        for _, entry in ipairs(list) do
          g.entries[#g.entries + 1] = entry
        end
      end
    end
  end
  return out
end

local function View(k)
  if views[k] == nil and towers[k] ~= nil then
    views[k] = Tower.view(towers[k])
  end
  return views[k]
end

local function Available(k)
  return towers[k] ~= nil and Tower.available(towers[k], towers)
end

-- the floor shown first in tower `k`: the first one not cleared, else the last
local function CurrentFloor(k)
  local view = View(k)
  for f, floor in ipairs(view.floors) do
    if floor.state ~= Tower.FLOOR.cleared then
      return f
    end
  end
  return math.max(1, #view.floors)
end

local function ShownGroups()
  return formats[shown.format] ~= nil and formats[shown.format].groups or {}
end

local function Entries()
  local group = ShownGroups()[shown.group]
  return group ~= nil and group.entries or {}
end

local function FocusedEntry()
  return Entries()[shown.entry]
end

local function FocusedFloor()
  local view = shown.page == PAGE.floors and View(shown.tower) or nil
  return view ~= nil and view.floors[shown.floor] or nil
end

-- true while the shown format is the rewards pass
local function PassShown()
  local format = formats[shown.format]
  return shown.page == PAGE.towers and format ~= nil and format.page == PASS_PAGE
end

-- the pass's steps: every tower of the formats that list towers, in their tabs' and groups' order
local function PassSteps()
  local out = {}
  for _, format in ipairs(formats) do
    for _, group in ipairs(format.page == PASS_PAGE and {} or format.groups) do
      for _, entry in ipairs(group.towers) do
        out[#out + 1] = {tower = entry.tower, group = group}
      end
    end
  end
  return out
end

-- the page of the pass step `k` (1-based) and its first step
local function PassPage(k)
  local per = layout.pass_steps_per_page
  local page = math.floor((k - 1) / per) + 1
  return page, (page - 1) * per + 1
end

-- the tower the star stands for: the shown tower on the floors page, the focused tower's on the
-- towers page (a coming tower keeps the one shown before it)
local function StarTower()
  local entry = FocusedEntry()
  if shown.page == PAGE.towers and entry ~= nil and entry.tower ~= nil then
    shown.tower = entry.tower
  end
  return shown.tower
end

-- the text of key `key` (a text key string), or ""
local function TextOf(key)
  if type(key) ~= "string" or key == "" then
    return ""
  end
  return Kit.text(VRFW.ids.crc32(key)) or ""
end

-- the tower's name: its declared name, else its chain's title
local function TowerName(k)
  local name = TextOf(towers[k].name)
  if name ~= "" then
    return name
  end
  local view = View(k)
  return view.board ~= nil and view.board.title or ""
end

-- ---- drawing pieces ------------------------------------------------------------------------------------------------

-- the atlas and the sprite of an `<atlas>:<sprite>` reference (split at the last colon)
local function SpriteReference(reference)
  return tostring(reference or ""):match("^(.+):([^:]+)$")
end

-- a quad of the next instance of `layer`: sprite `sprite` of atlas `atlas`, centred on (x, y), tinted `colour`
local function Quad(layer, atlas, sprite, x, y, w, h, colour, alpha)
  local idx = Kit.quad(layer, atlas, sprite, x - w / 2, y - h / 2, w, h, {alpha = alpha or 1})
  if idx ~= nil then
    Kit.colour(layer, idx, colour or WHITE)
  end
  return idx
end

-- a quad of art reference `reference` (`<atlas>:<sprite>`)
local function Art(layer, reference, x, y, w, h, colour, alpha)
  local atlas, sprite = SpriteReference(reference)
  if atlas == nil then
    return nil
  end
  return Quad(layer, atlas, sprite, x, y, w, h, colour, alpha)
end

-- a quad of the framework's plain shape `shape` (square, circle, ...)
local function Plain(layer, shape, x, y, w, h, colour, alpha)
  return Quad(layer, VRFW.screen_art.PLAIN, "vrfw_plain_" .. shape, x, y, w, h, colour, alpha)
end

-- a plain square filling box `box` ([left, top, width, height])
local function PlateBox(box, colour, alpha)
  return Plain(L.plate, "square", box[1] + box[3] / 2, box[2] + box[4] / 2, box[3], box[4], colour, alpha)
end

-- the crest of emblem key `emblem` (the game's 512 px crest texture)
local function Crest(layer, emblem, x, y, size, colour)
  if (emblem or "") == "" then
    return nil
  end
  return Quad(layer, VRFW.atlases.EMBLEM_FOLDER .. emblem .. ".g4tx", emblem, x, y, size, size, colour)
end

-- a card's body, a flat fill centred on (x, y) (the focused one stands out by its glow)
local function CardBody(x, y, w, h, colour)
  return Plain(L.card, "square", x, y, w, h, colour)
end

-- the drawn width of `text` on text line `idx` at size 1: the game's measure of the list text, else its character
-- units times text_unit_px
local function TextWidth(idx, text)
  return VRFW.text_fold.measure(L.text, idx, TEXT_ON, text) or VRFW.text_fold.width(text, layout.text_unit_px)
end

-- the next text line showing `text` from (x, y) (its left edge, its vertical centre) at size `scale`, shrunk to stay
-- inside `room` pixels when it is given (a long name never runs past its card)
local function Line(text, x, y, scale, room)
  if text == nil or text == "" then
    return
  end
  local idx = Kit.slot(L.text)
  if idx == nil then
    return
  end
  scale = scale or 1
  if room ~= nil then
    local width = TextWidth(idx, text)
    if width * scale > room and width > 0 then
      scale = math.max(0, room) / width
    end
  end
  Kit.show(L.text, idx)
  Kit.scale(L.text, idx, scale, scale)
  funcLuaMenuCommand(CMD.text, L.text, TEXT_ON, text, idx)
  funcLuaMenuCommand(CMD.text_visible, L.text, TEXT_ON, true, idx)
  Kit.place(L.text, idx, x - layout.text_offset * scale, y)
end

-- the focus look of the card centred on (x, y): the glow behind it and, on the towers page, the game's cursor at its
-- left edge (on the floors page the focused floor's node glows instead)
local function DrawFocus(x, y, w, h)
  local margin = layout.glow_margin * 2
  Plain(L.glow, "square", x, y, w + margin, h + margin, layout.colour_focus, layout.glow_alpha)
  if shown.page == PAGE.towers then
    funcLuaMenuCommand(CMD.position, L.cursor, x - w / 2 + layout.cursor_offset[1], -(y + layout.cursor_offset[2]), 0, 0)
    funcLuaMenuCommand(CMD.visible, L.cursor, 0, true)
  end
end

-- progress squares from (x, y): `done` of `total` lit (none past pip_limit: the counter says it)
local function DrawPips(x, y, done, total)
  if total > layout.pip_limit then
    return
  end
  for k = 1, total do
    Plain(L.node, "square", x + (k - 1) * layout.pip_pitch, y, layout.pip_size, layout.pip_size,
      k <= done and layout.colour_pip or layout.colour_pip_off)
  end
end

-- a card's picture in box (x, y centre, w, h): its art, else the crest; a locked one shaded with the lock over it
local function DrawPicture(art, emblem, x, y, w, h, locked, lock_size)
  local colour = locked and layout.colour_locked or WHITE
  if (art or "") ~= "" then
    Art(L.art, art, x, y, w, h, colour)
  else
    Crest(L.icon, emblem, x, y, math.min(w, h) * 0.8, locked and layout.colour_silhouette or WHITE)
  end
  if locked then
    Art(L.mark, layout.lock, x, y, lock_size, lock_size)
  end
end

-- ---- the left side: the star ------------------------------------------------------------------------------------

-- The star card wanted for `card`: his whole body inside the star box (VRFW.model_card fit: feet on its bottom edge).
local function StarWant(card)
  local box = layout.star_box
  return {card = card, team = 0, clips = layout.star_clips,
    box = {x = box[1], y = box[2], w = box[3], h = box[4]}, fit = true, centre = layout.star_centre}
end

-- The stars of the shown format kept loaded (hidden) beside the shown one: its shown group's towers first, then the
-- other groups' (each tower's star as its view shows it); the pool takes as many as it has layers.
local function PreloadStars()
  local out = {}
  local format = formats[shown.format]
  if format == nil then
    return out
  end
  local order = {shown.group}
  for g = 1, #format.groups do
    if g ~= shown.group then
      order[#order + 1] = g
    end
  end
  for _, g in ipairs(order) do
    for _, entry in ipairs(format.groups[g].entries) do
      local view = entry.tower ~= nil and View(entry.tower) or nil
      if view ~= nil then
        out[#out + 1] = StarWant(view.star)
      end
    end
  end
  return out
end

-- The star: the star tower's card (his base look until its reward is paid), his whole body inside its box. Every star of
-- the shown format is already loaded, so moving between towers, groups and formats only shows another model.
local function DrawStar()
  local view = View(StarTower())
  if view == nil or PassShown() then
    Star.set(nil)
    return
  end
  Star.set(StarWant(view.star), PreloadStars())
end

-- ---- the tabs ------------------------------------------------------------------------------------------------------

-- true when group `g` has a tower that can be played
local function GroupOpen(g)
  for _, entry in ipairs(g.towers) do
    if Available(entry.tower) then
      return true
    end
  end
  return false
end

-- true when format `f` has a tower that can be played
local function FormatOpen(f)
  if formats[f].page == PASS_PAGE then
    return true
  end
  for _, g in ipairs(formats[f].groups) do
    if GroupOpen(g) then
      return true
    end
  end
  return false
end

-- One row of icon-only tabs: `icons` in a row around `row` (its centre), the shown one (`shown_k`) larger with the bar
-- under it, the others dimmed, a lock on the ones `open` says no to; the prompts `glyphs` at the row's ends when it has
-- more than one tab, at `style.prompt_x`; pointer zones from `zone` + 1. `style` holds the row's sizes
-- ([config.karma_tower.screen]).
local function DrawTabRow(icons, shown_k, open, row, style, glyphs, zone)
  local count = math.min(#icons, layout.tab_limit)
  local cx, cy = row[1], row[2]
  for k = 1, count do
    local x = cx + (k - (count + 1) / 2) * style.pitch
    local on = k == shown_k
    local size = on and style.icon_shown or style.icon
    Art(L.icon, icons[k], x, cy, size[1], size[2], WHITE, on and 1 or layout.tab_alpha)
    if on then
      Plain(L.node, "square", x, cy + style.bar_drop, layout.tab_bar_size[1], layout.tab_bar_size[2],
        layout.colour_focus)
    end
    if not open(k) then
      Art(L.mark, layout.lock, x + layout.tab_lock_offset[1], cy + layout.tab_lock_offset[2], layout.tab_lock_size,
        layout.tab_lock_size)
    end
    zones[zone + k] = {x = x, y = cy, hw = style.pitch / 2, hh = style.icon_shown[2] / 2}
  end
  if count > 1 then
    Line(Kit.text(glyphs[1]), style.prompt_x[1], cy, layout.text_title)
    Line(Kit.text(glyphs[2]), style.prompt_x[2], cy, layout.text_title)
  end
end

-- The towers page's tab line: the format tabs with L2 / R2 on its left, the shown format's group tabs (its sub-tabs,
-- by source) with LB / RB on its right; a format declaring no group has no group tabs.
local function DrawTabs()
  local icons = {}
  for k, f in ipairs(formats) do
    icons[k] = f.icon
  end
  DrawTabRow(icons, shown.format, FormatOpen, layout.tab_row, {pitch = layout.tab_pitch,
    icon_shown = {layout.tab_icon_shown, layout.tab_icon_shown}, icon = {layout.tab_icon, layout.tab_icon},
    bar_drop = layout.tab_bar_drop, prompt_x = layout.prompt_x},
    {VRFW.menu_keys.GLYPH_FUNCL2, VRFW.menu_keys.GLYPH_FUNCR2}, ZONE.tab)
  local groups = ShownGroups()
  if groups[1] == nil or groups[1].id == "" then
    return
  end
  local group_icons = {}
  for k, g in ipairs(groups) do
    group_icons[k] = g.icon
  end
  DrawTabRow(group_icons, shown.group, function(k) return GroupOpen(groups[k]) end, layout.group_row,
    {pitch = layout.group_pitch, icon_shown = layout.group_icon_shown, icon = layout.group_icon,
      bar_drop = layout.group_bar_drop, prompt_x = layout.group_prompt_x},
    {VRFW.menu_keys.GLYPH_FUNCL1, VRFW.menu_keys.GLYPH_FUNCR1}, ZONE.group)
end

-- ---- the towers page -----------------------------------------------------------------------------------------------

-- what a card of `entry` shows: its art, crest, title, name or second line (a tower whose week has not opened yet:
-- the days left), cleared and floor counts, and whether it is locked
local function EntryLook(entry)
  if entry.upcoming ~= nil then
    return {art = entry.upcoming.art, title = TextOf(entry.upcoming.title), line = Kit.text(T.soon), locked = true}
  end
  local k, view = entry.tower, View(entry.tower)
  local tower = towers[k]
  local locked = not Available(k)
  local line = Kit.format(T.counter, view.cleared, #view.floors)
  local wait, days = nil, nil
  if locked then
    wait, days = Tower.wait_text(tower)
  end
  return {art = tower.art, art_small = tower.art_small, emblem = tower.crest, title = TextOf(tower.title),
    name = TowerName(k),
    line = wait ~= nil and Kit.format(wait, days) or line, cleared = view.cleared, floors = #view.floors,
    locked = locked}
end

-- The large card: the focused entry, its picture filling it with a shade under its title and name.
local function DrawFeatured(entry, focused)
  local box = layout.featured_box
  local x, y = box[1] + box[3] / 2, box[2] + box[4] / 2
  local look = EntryLook(entry)
  if focused then
    DrawFocus(x, y, box[3], box[4])
  end
  CardBody(x, y, box[3], box[4], look.locked and layout.colour_card_locked or layout.colour_card)
  local inset = layout.art_inset * 2
  DrawPicture(look.art, look.emblem, x, y, box[3] - inset, box[4] - inset, look.locked, layout.lock_size)
  local band_top = layout.featured_title[2] - layout.pip_size
  Plain(L.shade, "square", x, (band_top + box[2] + box[4] - layout.art_inset) / 2, box[3] - inset,
    box[2] + box[4] - layout.art_inset - band_top, layout.colour_shade, layout.glow_alpha)
  -- the text column ends at the picture's right edge, the name's before the progress squares when they are drawn
  local right = box[1] + box[3] - layout.art_inset - layout.text_margin
  local pips = look.floors ~= nil and look.floors <= layout.pip_limit
  local name_right = pips and layout.pips_first[1] - layout.pip_size / 2 - layout.text_margin or right
  Line(look.title, layout.featured_title[1], layout.featured_title[2], layout.text_title,
    right - layout.featured_title[1])
  Line(look.name or look.line, layout.featured_name[1], layout.featured_name[2], layout.text_large,
    name_right - layout.featured_name[1])
  if look.floors ~= nil then
    DrawPips(layout.pips_first[1], layout.pips_first[2], look.cleared, look.floors)
    Line(look.line, layout.featured_counter[1], layout.featured_counter[2], layout.text_title)
  end
  zones[shown.entry] = {x = x, y = y, hw = box[3] / 2, hh = box[4] / 2}
end

-- a small card of `entry` at grid place `place` (0-based among the shown ones), pointer zone `zone`
local function DrawSmall(entry, place, zone)
  local w, h = layout.grid_size[1], layout.grid_size[2]
  local left = layout.grid_first[1] + (place % layout.grid_columns) * layout.grid_pitch[1]
  local top = layout.grid_first[2] + math.floor(place / layout.grid_columns) * layout.grid_pitch[2]
  local look = EntryLook(entry)
  CardBody(left + w / 2, top + h / 2, w, h, look.locked and layout.colour_card_locked or layout.colour_card)
  local inset = layout.art_inset
  -- the small picture: the art's cut at the small card's aspect when the tower declares one (never stretched)
  local art = (look.art_small or "") ~= "" and look.art_small or look.art
  DrawPicture(art, look.emblem, left + inset + layout.grid_art_width / 2, top + h / 2, layout.grid_art_width,
    h - inset * 2, look.locked, layout.lock_size_small)
  local title = look.title ~= "" and look.title or look.name
  local right = left + w - layout.text_margin
  Line(title, left + layout.grid_title[1], top + layout.grid_title[2], layout.text_title,
    right - left - layout.grid_title[1])
  Line(look.line, left + layout.grid_line[1], top + layout.grid_line[2], layout.text_small,
    right - left - layout.grid_line[1])
  zones[zone] = {x = left + w / 2, y = top + h / 2, hw = w / 2, hh = h / 2}
end

-- the entries the small cards show: every entry but the focused one, in order, a window of `room` of them around the
-- focused entry's place (the ones just before and after it)
local function SmallEntries(entries, room)
  local others = {}
  for e = 1, #entries do
    if e ~= shown.entry then
      others[#others + 1] = e
    end
  end
  local first = math.max(1, math.min(shown.entry - math.floor(room / 2), #others - room + 1))
  local out = {}
  for k = first, math.min(#others, first + room - 1) do
    out[#out + 1] = others[k]
  end
  return out
end

-- The towers page: the focused entry as the large card, the others as small cards under it.
local function DrawTowersPage()
  local entries = Entries()
  if entries[shown.entry] == nil then
    return
  end
  DrawFeatured(entries[shown.entry], true)
  local room = math.min(layout.grid_columns * layout.grid_rows, CARD_LIMIT - 1)
  for place, e in ipairs(SmallEntries(entries, room)) do
    DrawSmall(entries[e], place - 1, e)
  end
end

-- ---- the floors page -----------------------------------------------------------------------------------------------

-- the first floor row shown (row 1 = the top floor), moved so that the focused floor is in view
local function FloorTop(count)
  local row = count - shown.floor + 1
  local top = math.max(math.min(shown.floor_top, row), row - layout.floors_shown + 1)
  shown.floor_top = math.max(1, math.min(top, math.max(1, count - layout.floors_shown + 1)))
  return shown.floor_top
end

-- the centre y of floor row `place` (1-based among the shown rows)
local function RowCentre(place)
  return layout.floor_first[2] + (place - 1) * layout.floor_pitch + layout.floor_size[2] / 2
end

-- The section bar: the tower's name and floor count, and the cleared counter.
local function DrawSection(view)
  local bar = layout.section_box
  local cy = bar[2] + bar[4] / 2
  PlateBox(bar, layout.colour_plate)
  -- one floor reads «1 floor», more «N floors» (a text each)
  local section = #view.floors == 1 and T.section_one or T.section
  local counter_x = bar[1] + bar[3] - layout.section_margin - layout.counter_width
  Line(Kit.format(section, TowerName(shown.tower), #view.floors), bar[1] + layout.section_margin, cy,
    layout.text_title, counter_x - layout.text_margin - bar[1] - layout.section_margin)
  Line(Kit.format(T.counter, view.cleared, #view.floors), counter_x, cy, layout.text_title, layout.counter_width)
end

-- The tower's column: a line between two shown nodes (lit once the lower floor is cleared), past the ends while
-- floors are out of view, and a node per shown floor (the cleared mark, else its number).
local function DrawColumn(view, top, rows)
  local x, count = layout.node_x, #view.floors
  local reach = layout.floor_pitch / 2
  for place = 1, rows do
    local f = count - (top + place - 1) + 1
    local y = RowCentre(place)
    local below_lit = view.floors[f - 1] ~= nil and view.floors[f - 1].state == Tower.FLOOR.cleared
    if f > 1 then
      Plain(L.plate, "square", x, y + reach / 2, layout.spine_width, reach, below_lit and layout.colour_spine or
        layout.colour_spine_dim)
    end
    if f < count then
      local lit = view.floors[f].state == Tower.FLOOR.cleared
      Plain(L.plate, "square", x, y - reach / 2, layout.spine_width, reach, lit and layout.colour_spine or
        layout.colour_spine_dim)
    end
  end
  for place = 1, rows do
    local f = count - (top + place - 1) + 1
    local floor, y = view.floors[f], RowCentre(place)
    local colour = ({[Tower.FLOOR.cleared] = layout.colour_node_cleared, [Tower.FLOOR.open] = layout.colour_node_current,
      [Tower.FLOOR.locked] = layout.colour_node_locked})[floor.state]
    if f == shown.floor then
      Plain(L.glow, "circle", x, y, layout.node_size + layout.glow_margin * 4, layout.node_size + layout.glow_margin * 4,
        layout.colour_focus, layout.glow_alpha)
    end
    Plain(L.card, "circle", x, y, layout.node_size, layout.node_size, colour)
    if floor.state == Tower.FLOOR.cleared then
      Art(L.mark, layout.cleared, x, y, layout.node_size * 0.7, layout.node_size * 0.7)
    else
      Line(tostring(f), x + layout.node_number_dx, y, layout.text_title)
    end
  end
end

-- floor card of floor `f` in shown row `place`: its picture fading into the card, its number, rival, level and last
-- line (a locked floor gives nothing away), the rival's crest
local function DrawFloor(view, f, place, locked_tower)
  local floor = view.floors[f]
  local w, h = layout.floor_size[1], layout.floor_size[2]
  local left, cy = layout.floor_first[1], RowCentre(place)
  local locked = floor.state == Tower.FLOOR.locked or locked_tower
  if f == shown.floor then
    DrawFocus(left + w / 2, cy, w, h)
  end
  CardBody(left + w / 2, cy, w, h, locked and layout.colour_card_locked or layout.colour_card)
  local art_w = w * layout.floor_art_share
  DrawPicture(not locked and floor.art or "", not locked and floor.emblem or "", left + art_w / 2, cy, art_w, h, locked,
    layout.lock_size)
  Art(L.shade, layout.fade, left + art_w * 0.7, cy, art_w * 0.6, h, locked and layout.colour_card_locked or
    layout.colour_card)
  local tx, top = left + w * layout.floor_text_share, cy - h / 2
  local lines = layout.floor_lines
  -- the text column ends at the card's right edge; the rival's name, beside the crest, before the crest
  local room = left + w - layout.text_margin - tx
  local crest_left = left + w + layout.floor_crest_offset[1] - layout.floor_crest_size / 2
  local name_room = crest_left - layout.text_margin - tx
  Line(Kit.format(T.floor, f), tx, top + lines[1], layout.text_small, name_room)
  if locked then
    Line(Kit.text(T.hidden), tx, top + lines[2], layout.text_large, room)
    Line(Kit.format(T.locked, math.max(1, f - 1)), tx, top + lines[3], layout.text_small, room)
  else
    Line(floor.rival, tx, top + lines[2], layout.text_large, name_room)
    Line(Kit.format(T.level, floor.level or 0), tx, top + lines[3], layout.text_small, room)
    Crest(L.icon, floor.emblem, left + w + layout.floor_crest_offset[1], top + layout.floor_crest_offset[2],
      layout.floor_crest_size, WHITE)
    if floor.state == Tower.FLOOR.cleared then
      Line(Kit.text(T.replay), tx, top + lines[4], layout.text_small, room)
    end
  end
  zones[place] = {x = left + w / 2, y = cy, hw = w / 2, hh = h / 2, floor = f}
end

-- The scroll bar beside the floors, only when the tower has more floors than fit: the track and the thumb.
local function DrawScroll(top, count)
  local shown_rows = layout.floors_shown
  if count <= shown_rows then
    return
  end
  local box = layout.scroll_box
  PlateBox(box, layout.colour_scroll)
  local thumb = math.max(layout.scroll_thumb_least, box[4] * shown_rows / count)
  local y = box[2] + (box[4] - thumb) * (top - 1) / (count - shown_rows)
  Plain(L.plate, "square", box[1] + box[3] / 2, y + thumb / 2, box[3], thumb, layout.colour_scroll_thumb)
end

-- The floors page: the section bar, the column of nodes, the floor cards in view and the scroll bar.
local function DrawFloorsPage()
  local view = View(shown.tower)
  local count = #view.floors
  DrawSection(view)
  if count == 0 then
    return
  end
  local top = FloorTop(count)
  local rows = math.min(layout.floors_shown, count - top + 1, CARD_LIMIT)
  DrawColumn(view, top, rows)
  local locked_tower = not Available(shown.tower)
  for place = 1, rows do
    DrawFloor(view, count - (top + place - 1) + 1, place, locked_tower)
  end
  DrawScroll(top, count)
end

-- ---- the rewards pass -----------------------------------------------------------------------------------------------

-- What pass step `st` shows: its tower's view, its state (claimed, available: cleared and waiting for Accept, locked),
-- its top line (the tower's title, else its group's), its name and its first reward with the count of them all.
local function StepLook(st)
  local view = View(st.tower)
  local tower = towers[st.tower]
  local title = TextOf(tower.title)
  if title == "" then
    title = TextOf(st.group.title)
  end
  local rewards = view.rewards or {}
  local count = 0
  for _, r in ipairs(rewards) do
    count = count + (r.count or 1)
  end
  return {view = view, state = Tower.pass_state(view), title = title, name = TowerName(st.tower),
    art = (tower.art_small or "") ~= "" and tower.art_small or tower.art, first = rewards[1], count = count}
end

-- the name of reward `r` (the game's), else its kind's text
local function RewardName(r)
  if r == nil then
    return ""
  end
  return VRFW.chain.reward_name(r) or TextOf((layout.reward_kind[r.kind] or {}).text)
end

-- One step of the pass at place `place` (0-based on its page): the tower's picture, its lines, the reward (the kind's
-- icon, the name, the count) and the state's band; pointer zone `place` + 1.
local function DrawStep(look, place, focused)
  local w, h = layout.pass_size[1], layout.pass_size[2]
  local left, top = layout.pass_first[1] + place * layout.pass_pitch, layout.pass_first[2]
  local x, y = left + w / 2, top + h / 2
  local locked = look.state == Tower.PASS.locked
  if focused then
    DrawFocus(x, y, w, h)
  end
  CardBody(x, y, w, h, locked and layout.colour_card_locked or layout.colour_card)
  local inset, art_h = layout.art_inset, layout.pass_art_height
  DrawPicture(look.art, "", x, top + inset + art_h / 2, w - inset * 2, art_h, locked, layout.lock_size_small)
  if look.state == Tower.PASS.claimed then
    Art(L.mark, layout.cleared, left + w - inset - layout.pass_mark_size / 2, top + inset + layout.pass_mark_size / 2,
      layout.pass_mark_size, layout.pass_mark_size)
  end
  local room = w - layout.text_margin * 2
  local tx = left + layout.text_margin
  Line(look.title, tx, top + layout.pass_lines[1], layout.text_small, room)
  Line(look.name, tx, top + layout.pass_lines[2], layout.text_title, room)
  local kind = look.first ~= nil and layout.reward_kind[look.first.kind] or {}
  local icon = layout.pass_reward_icon
  Art(L.icon, kind.icon, left + layout.text_margin + icon / 2, top + layout.pass_reward_lines[1], icon, icon)
  local rx = left + layout.text_margin * 2 + icon
  Line(RewardName(look.first), rx, top + layout.pass_reward_lines[1], layout.text_small, left + w - layout.text_margin - rx)
  Line(Kit.format(T.pass_reward, look.count), rx, top + layout.pass_reward_lines[2], layout.text_title)
  local band = layout.pass_band_height
  local colour = ({[Tower.PASS.claimed] = layout.colour_node_cleared, [Tower.PASS.available] = layout.colour_node_current,
    [Tower.PASS.locked] = layout.colour_node_locked})[look.state]
  PlateBox({left, top + h - band, w, band}, colour)
  local label = ({[Tower.PASS.claimed] = T.pass_claimed, [Tower.PASS.available] = T.pass_claim,
    [Tower.PASS.locked] = T.pass_locked})[look.state]
  Line(Kit.text(label), tx, top + h - band / 2, layout.text_small, room)
  zones[place + 1] = {x = x, y = y, hw = w / 2, hh = h / 2}
end

-- The rewards pass: its title and claimed counter, the shown page's steps, the page's track (a node per step, lit up
-- to the claimed ones), the page indicator and the focused step's detail (its reward's player face).
local function DrawPass()
  funcLuaMenuCommand(CMD.visible, L.face, 0, false)
  if #pass == 0 then
    return
  end
  shown.step = math.max(1, math.min(shown.step, #pass))
  local looks, claimed = {}, 0
  for k, st in ipairs(pass) do
    looks[k] = StepLook(st)
    if looks[k].state == Tower.PASS.claimed then
      claimed = claimed + 1
    end
  end
  Line(Kit.text(T.pass_title), layout.pass_title[1], layout.pass_title[2], layout.text_large)
  Line(Kit.format(T.pass_count, claimed, #pass), layout.pass_count_x, layout.pass_title[2], layout.text_title)
  local page, first = PassPage(shown.step)
  local pages = PassPage(#pass)
  local last = math.min(#pass, first + layout.pass_steps_per_page - 1)
  local w, ty, node = layout.pass_size[1], layout.pass_track_y, layout.pass_node_size
  for k = first, last do
    local place = k - first
    DrawStep(looks[k], place, k == shown.step)
    local nx = layout.pass_first[1] + place * layout.pass_pitch + w / 2
    if k < last then
      local lit = looks[k].state == Tower.PASS.claimed
      Plain(L.plate, "square", nx + layout.pass_pitch / 2, ty, layout.pass_pitch, layout.spine_width,
        lit and layout.colour_spine or layout.colour_spine_dim)
    end
    local colour = ({[Tower.PASS.claimed] = layout.colour_node_cleared, [Tower.PASS.available] = layout.colour_node_current,
      [Tower.PASS.locked] = layout.colour_node_locked})[looks[k].state]
    Plain(L.node, "circle", nx, ty, node, node, colour)
    Line(tostring(k), nx + layout.node_number_dx, ty, layout.text_small)
  end
  Line(Kit.format(T.counter, page, pages), layout.pass_page[1], layout.pass_page[2], layout.text_title)
  -- the focused step's detail
  local box, look = layout.pass_detail_box, looks[shown.step]
  PlateBox(box, layout.colour_plate)
  local face = layout.pass_face
  local room = box[3] + face[1] - face[2] / 2 - layout.text_margin * 2
  local lines = layout.pass_detail_lines
  local tx = box[1] + layout.text_margin * 2
  Line(look.title ~= "" and (look.title .. " · " .. look.name) or look.name, tx, box[2] + lines[1], layout.text_title, room)
  local names = {}
  for _, r in ipairs(look.view.rewards or {}) do
    names[#names + 1] = RewardName(r)
  end
  Line(table.concat(names, ", "), tx, box[2] + lines[2], layout.text_title, room)
  local hint = ({[Tower.PASS.claimed] = T.pass_hint_claimed, [Tower.PASS.available] = T.pass_hint_claim,
    [Tower.PASS.locked] = T.pass_hint_locked})[look.state]
  local wait, days = Tower.wait_text(towers[pass[shown.step].tower])
  Line(wait ~= nil and Kit.format(wait, days) or Kit.text(hint), tx, box[2] + lines[3], layout.text_small, room)
  if look.first ~= nil and look.first.kind == "player" then
    VRFW.face_icon.card(L.face, 0, {card = look.first.id}, box[1] + box[3] + face[1], box[2] + box[4] / 2, face[2])
  end
end

-- The focused floor's background over the screen's (a locked floor's shaded); none declared: the screen's own.
local function DrawFloorBackground()
  local floor = FocusedFloor()
  if floor == nil or (floor.background or "") == "" then
    Kit.hide_off_screen(L.floor_background, 0)
    return
  end
  local atlas, sprite = SpriteReference(floor.background)
  local texture = atlas ~= nil and Kit.texture(atlas) or nil
  if not texture then
    Kit.hide_off_screen(L.floor_background, 0)
    return
  end
  local locked = floor.state == Tower.FLOOR.locked or not Available(shown.tower)
  Kit.textured_quad(L.floor_background, 0, texture, VRFW.ids.crc32(sprite), 960, 540, 1920, 1080)
  Kit.colour(L.floor_background, 0, locked and layout.colour_floor_locked or WHITE)
end

-- The line under the screen: the focused rival's name once his floor is open (a locked floor gives nothing away), else,
-- for a tower whose week has not opened yet, the days left.
local function DrawGuideLine()
  local text = ""
  local floor = FocusedFloor()
  local k = StarTower()
  if floor ~= nil and floor.state ~= Tower.FLOOR.locked and Available(k) then
    text = floor.rival or ""
  elseif towers[k] ~= nil then
    local wait, days = Tower.wait_text(towers[k])
    text = wait ~= nil and Kit.format(wait, days) or ""
  end
  funcLuaMenuCommand(CMD.text, L.guide_line, L.guide_text, text, 0)
end

-- The button guide of the page: open a tower, R2 (formats) and R1 (groups), or play the floor and its squad.
-- the R2 prompt's text id: the next group's name, else «Series»
local function NextGroupText()
  local groups = ShownGroups()
  local next_group = groups[shown.group % math.max(1, #groups) + 1]
  local title = next_group ~= nil and next_group.title or ""
  return title ~= "" and VRFW.ids.crc32(title) or T.sources
end

local function SetButtonGuide()
  local entries
  if shown.page == PAGE.floors then
    entries = {{text = T.play, icon = VRFW.menu_keys.GLYPH_ENTER, command = KEY.enter},
      {text = T.squad, icon = VRFW.menu_keys.GLYPH_FUNC3, command = KEY.squad}}
  elseif PassShown() then
    entries = {{text = T.pass_claim_prompt, icon = VRFW.menu_keys.GLYPH_ENTER, command = KEY.enter}}
    if #formats > 1 then
      entries[#entries + 1] = {text = T.formats, icon = VRFW.menu_keys.GLYPH_FUNCR2, command = KEY.next}
    end
    if PassPage(#pass) > 1 then
      entries[#entries + 1] = {text = T.pass_page, icon = VRFW.menu_keys.GLYPH_FUNCR1, command = KEY.group_next}
    end
  else
    entries = {{text = T.open, icon = VRFW.menu_keys.GLYPH_ENTER, command = KEY.enter}}
    if #formats > 1 then
      entries[#entries + 1] = {text = T.formats, icon = VRFW.menu_keys.GLYPH_FUNCR2, command = KEY.next}
    end
    if #ShownGroups() > 1 then
      entries[#entries + 1] = {text = NextGroupText(), icon = VRFW.menu_keys.GLYPH_FUNCR1, command = KEY.group_next}
    end
  end
  VRFW.footer_prompts.set(SCREEN, MENU, entries, {guide = L.button_guide})
end

local function DrawAll()
  state.redraw_frames = 0
  zones = {}
  Kit.begin()
  funcLuaMenuCommand(CMD.visible, L.cursor, 0, false)
  DrawStar()
  if shown.page == PAGE.floors then
    funcLuaMenuCommand(CMD.visible, L.face, 0, false)
    DrawFloorsPage()
  elseif PassShown() then
    DrawTabs()
    DrawPass()
  else
    funcLuaMenuCommand(CMD.visible, L.face, 0, false)
    DrawTabs()
    DrawTowersPage()
  end
  Kit.finish()
  DrawFloorBackground()
  DrawGuideLine()
end

-- ---- actions -------------------------------------------------------------------------------------------------------

-- Leaves the mode (Step): the screen fades out with the star still shown, the star model is freed, and the game
-- resets straight back into the «Game modes» scene under the black screen (its first page fades it in).
local function Leave()
  VRFW.param.clear(Tower.param("tower"))
  fade.pending = false   -- a fade-in still due never comes after the fade-out
  VRFW.reset.fade(true, ROOT_FADE.time)
  state.closing, state.fading, state.close_frames = true, true, 0
  Log("leave", "tower", shown.tower, "floor", shown.floor)
end

-- The screen takes keys again: a launch did not go ahead, or a floor's story played to its end.
local function Resume(why)
  Log("the screen takes keys again:", tostring(why))
  VRFW.param.clear(Tower.param("tower"))
  state.ready = true
  DrawAll()
end

-- waits until the star model is freed (or the limit); call it from a coroutine
local function WaitStarReleased()
  Star.hide()
  local frames = 0
  while not Star.released() and frames < WAIT.close_frames do
    frames = frames + 1
    coroutine.yield()
  end
end

-- Every screen layer hidden while the rival squad, an action's menu or a talk is up (each draws a whole screen of its
-- own).
local OWN_LAYERS = {L.backdrop, L.floor_background, L.plate, L.glow, L.card, L.node, L.art, L.shade, L.icon, L.mark,
  L.text, L.face}
local SQUAD_HIDES = {L.retail_background, L.header, L.guide_line, L.cursor, L.button_guide}
for _, layer in ipairs(OWN_LAYERS) do
  SQUAD_HIDES[#SQUAD_HIDES + 1] = layer
end
for layer in pairs(L_KEY_GUIDES) do
  SQUAD_HIDES[#SQUAD_HIDES + 1] = layer
end

-- Plays the focused floor (or the story sequence `key` names, after a match came back) over the screen, once the star
-- model is freed: a story floor's talks play here; the floor's match starts from this screen, whose way back opens it
-- again on the same tower. Call it from the coroutine over the screen.
local function PlayFloor(key)
  state.ready = false
  WaitStarReleased()
  VRFW.param.replace(Tower.param("tower"), shown.tower - 1)
  -- a talk plays over the menus: the screen's layers are not drawn meanwhile, as under the rival squad; the menu itself
  -- stays shown, because the talk's own window (vs_route_event_window) is a menu drawn with the others, as over the
  -- event editor's screen, which never hid itself
  local hidden = nil
  local function Cover(on)
    if on then
      hidden = VRFW.pose_row.hide_layers(SQUAD_HIDES)
      Log("talk cover on:", #hidden, "layer(s) hidden")
    else
      VRFW.pose_row.show_layers(hidden)
      hidden = nil
      Log("talk cover off")
    end
  end
  local result, why = Tower.play(View(shown.tower), shown.floor, Resume, key, Cover)
  if result == "match" then
    return
  end
  if result ~= "done" then
    Log.warn("floor", shown.floor, "of tower", towers[shown.tower].id, "did not play:", tostring(why))
    funcLuaCommand(VRFW.commands.SND_PLAY_SE, SE.buzzer)
  end
  views = {}
  shown.floor = CurrentFloor(shown.tower)
  Resume(result == "done" and "story played" or why)
end

-- Plays the focused floor: inside the screen's own coroutine when it runs there (Accept on the rival squad), else in
-- a new one over the screen. A key callback can run inside a coroutine of the game's menu code, not ours: PlayFloor's
-- waits there would yield the game's coroutine and the screen would stand still.
local function Play()
  if over_screen ~= nil and coroutine.running() == over_screen then
    PlayFloor()
  else
    state.ready = false
    over_screen = coroutine.create(PlayFloor)
  end
end

-- The focused floor's rival squad over the screen (the star model freed first); Accept there plays the floor.
local function ShowSquad()
  WaitStarReleased()
  if Tower.squad(View(shown.tower), shown.floor, SQUAD_HIDES) then
    Play()
  else
    state.ready = true
    DrawAll()
  end
end

-- the header as the screen sets it up (its title on the bar, the framework's mode plate)
local function SetupHeader()
  SetupSoccerTopCommonHeaderLayerInfo(L.header, VRFW.ids.crc32(HEADER.atlas), HEADER.title, HEADER.main_icon,
    HEADER.sub_icon, HEADER.mode_base, HEADER.title, HEADER.main_icon_node, HEADER.sub_icon_node, HEADER.mode_base_node)
  SwapSoccerTopCommonHeaderMenuModeIconTexture(HEADER.mode_plate)
  UpdateHeader(HEADER.kind)
  funcLuaMenuCommand(CMD.text, L.header, L.header_text, Kit.text(T.title), 0)
end

-- the screen's own layers drawn or not while an action's menu stands over it (its background and header stay)
local function OwnLayersShown(on)
  if on then
    SetupHeader()
    Kit.forget()
    DrawAll()
    return
  end
  for _, layer in ipairs(OWN_LAYERS) do
    Kit.hide_all(layer)
  end
  Kit.hide_off_screen(L.floor_background, 0)
  funcLuaMenuCommand(CMD.visible, L.face, 0, false)
  funcLuaMenuCommand(CMD.visible, L.cursor, 0, false)
  funcLuaMenuCommand(CMD.text, L.guide_line, L.guide_text, "", 0)
end

-- Opens action `b`'s game menu over the screen as the game's top menus do (VRFW.menu_over.side): its header type and
-- title, its parameters, the help screen's closer; the star model is freed first and comes back after.
local function OpenAction(b)
  WaitStarReleased()
  local params = {}
  for _, pair in ipairs(b.params) do
    params[#params + 1] = {pair[1], pair[2]}
  end
  if b.help_closer then
    params[#params + 1] = {VRFW.menu_keys.HELP_CLOSER, VRFW.ids.crc32(b.menu)}
  end
  Log("action", b.key, "opens", b.menu)
  VRFW.menu_over.side({screen = MENU, menu = b.menu, params = params, shown = OwnLayersShown, header = function()
    if b.header_type == 0 then
      return
    end
    SetupSoccerTopCommonHeaderLayerTextLocator(HEADER.sub_titles[1], HEADER.sub_titles[2], HEADER.sub_titles[3])
    SwapSoccerTopCommonHeaderByHeaderType(b.header_type)
    if b.header_title ~= 0 then
      funcLuaMenuCommand(CMD.text, L.header, L.header_text, Kit.text(b.header_title), 0)
    end
  end})
  state.ready = true
  DrawAll()
end

-- true when the focused floor can be played: the floors page, its tower open and the floor not locked
local function Playable()
  local floor = FocusedFloor()
  return floor ~= nil and floor.state ~= Tower.FLOOR.locked and (floor.game or 0) ~= 0 and Available(shown.tower)
end

local function Buzz()
  funcLuaCommand(VRFW.commands.SND_PLAY_SE, SE.buzzer)
end

-- the coroutine `fn` runs over the screen from the next Step (the screen takes no key meanwhile)
local function RunOverScreen(fn)
  funcLuaCommand(VRFW.commands.SND_PLAY_SE, SE.decide)
  state.ready = false
  over_screen = coroutine.create(fn)
end

-- the floors page of tower `k`, its current floor focused and in view
local function OpenFloors(k)
  shown.page, shown.tower = PAGE.floors, k
  shown.floor, shown.floor_top = CurrentFloor(k), 1
  SetButtonGuide()
  DrawAll()
end

-- the format, group and entry that list tower `k` become the shown ones
local function ShowTowerEntry(k)
  for f, format in ipairs(formats) do
    for g, group in ipairs(format.groups) do
      for e, entry in ipairs(group.entries) do
        if entry.tower == k then
          shown.format, shown.group, shown.entry = f, g, e
        end
      end
    end
  end
end

-- the towers page, the focus on the shown tower's entry when it has one
local function OpenTowers()
  shown.page = PAGE.towers
  ShowTowerEntry(shown.tower)
  SetButtonGuide()
  DrawAll()
end

local function Accept()
  if PassShown() then
    local st = pass[shown.step]
    local view = st ~= nil and View(st.tower) or nil
    if view == nil or Tower.pass_state(view) ~= Tower.PASS.available then
      Buzz()
      return
    end
    local given, why = Tower.claim(view)
    if given == nil then
      Log.warn("the reward of tower", towers[st.tower].id, "was not claimed:", tostring(why))
      Buzz()
      return
    end
    funcLuaCommand(VRFW.commands.SND_PLAY_SE, SE.decide)
    views = {}
    DrawAll()
    return
  end
  if shown.page == PAGE.towers then
    local entry = FocusedEntry()
    if entry == nil or entry.tower == nil or not Available(entry.tower) or #View(entry.tower).floors == 0 then
      Buzz()
      return
    end
    funcLuaCommand(VRFW.commands.SND_PLAY_SE, SE.decide)
    OpenFloors(entry.tower)
    return
  end
  if not Playable() then
    Buzz()
    return
  end
  funcLuaCommand(VRFW.commands.SND_PLAY_SE, SE.decide)
  Play()
end

local function Squad()
  if not Playable() then
    Buzz()
    return
  end
  RunOverScreen(ShowSquad)
end

-- the cards' focus moved: the move sound, the screen drawn again
local function FocusMoved()
  funcLuaCommand(VRFW.commands.SND_PLAY_SE, SE.move)
  DrawAll()
end

-- the focus goes to entry `e` of the shown format
local function FocusEntry(e)
  if e == shown.entry or Entries()[e] == nil then
    return
  end
  shown.entry = e
  FocusMoved()
end

-- the focus goes to pass step `k`
local function FocusStep(k)
  if k == shown.step or pass[k] == nil then
    return
  end
  local was = PassPage(shown.step)
  shown.step = k
  if PassPage(k) ~= was then
    SetButtonGuide()
  end
  FocusMoved()
end

-- the focus goes to floor `f` of the shown tower
local function FocusFloor(f)
  if f == shown.floor or View(shown.tower).floors[f] == nil then
    return
  end
  shown.floor = f
  FocusMoved()
end

-- format `f` is shown, the focus on its first group's first entry
local function ShowFormat(f)
  if f == shown.format or formats[f] == nil then
    return
  end
  shown.format, shown.group, shown.entry = f, 1, 1
  SetButtonGuide()
  FocusMoved()
end

-- group `g` of the shown format is shown, the focus on its first entry
local function ShowGroup(g)
  if g == shown.group or ShownGroups()[g] == nil then
    return
  end
  shown.group, shown.entry = g, 1
  SetButtonGuide()
  FocusMoved()
end

-- the step `direction` (-1, 1) from `k` among `count`, past the last one the first
local function Wrap(k, direction, count)
  return (k - 1 + direction) % count + 1
end

-- the previous (-1) or the next (1) format (L2 / R2) or group (LB / RB) of the towers page
local function SwitchFormat(direction)
  if shown.page == PAGE.towers and #formats > 1 then
    ShowFormat(Wrap(shown.format, direction, #formats))
  end
end

local function SwitchGroup(direction)
  if PassShown() then
    -- the same place on the previous / next page (the last page's last step when it is shorter)
    local pages, per = PassPage(#pass), layout.pass_steps_per_page
    if pages > 1 then
      local page = PassPage(shown.step)
      local target = Wrap(page, direction, pages)
      FocusStep(math.min(#pass, shown.step + (target - page) * per))
    end
    return
  end
  local count = #ShownGroups()
  if shown.page == PAGE.towers and count > 1 then
    ShowGroup(Wrap(shown.group, direction, count))
  end
end

-- a d-pad move on the towers page: right / down the next entry, left / up the one before (the focused one is the large
-- card)
local function MoveTowers(dx, dy)
  local step = (dx ~= 0) and dx or dy
  FocusEntry(shown.entry + step)
end

-- a d-pad move: on the floors page up to the floor above, down to the one below; on the pass left / right
local function Move(dx, dy)
  if shown.page == PAGE.floors then
    if dy ~= 0 then
      FocusFloor(shown.floor - dy)
    end
  elseif PassShown() then
    if dx ~= 0 then
      FocusStep(shown.step + dx)
    end
  else
    MoveTowers(dx, dy)
  end
end

local KEY_MOVES = {[FN.left] = function() Move(-1, 0) end, [FN.right] = function() Move(1, 0) end,
  [FN.up] = function() Move(0, -1) end, [FN.down] = function() Move(0, 1) end, [FN.accept] = Accept,
  [FN.squad] = Squad, [FN.previous] = function() SwitchFormat(-1) end, [FN.next] = function() SwitchFormat(1) end,
  [FN.group_previous] = function() SwitchGroup(-1) end, [FN.group_next] = function() SwitchGroup(1) end}

local function Busy()
  return not state.ready or state.closing
end

-- The screen's own actions handed to the shortcut bar (docs/framework/top-bar.md §19): each opens its game menu over
-- the screen; refused (buzzer) while the screen is busy.
local function OfferActions()
  local list = {}
  for _, b in ipairs(rail) do
    list[#list + 1] = {key = b.key, icon = b.icon, run = function()
      if Busy() or over_screen ~= nil then
        Buzz()
        return
      end
      RunOverScreen(function() OpenAction(b) end)
    end}
  end
  VRFW.top_bar.screen_actions(list)
end

-- The shortcut bar's gate on this screen ([[VRFW.ExtensionPoint]] gate of Interface/Menus/top_bar.toml): shown while nothing
-- plays over the screen and it is not closing.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.karma_tower_screen = {bar_shown = function()
  return over_screen == nil and not state.closing
end}

-- what a pointer zone stands for: a tab, a group tab, a card of the shown page
local function ZoneFocus(zone)
  if zone > ZONE.group then
    return function() ShowGroup(zone - ZONE.group) end
  elseif zone > ZONE.tab then
    return function() ShowFormat(zone - ZONE.tab) end
  elseif shown.page == PAGE.floors then
    return function() FocusFloor(zones[zone] ~= nil and zones[zone].floor or shown.floor) end
  elseif PassShown() then
    local _, first = PassPage(shown.step)
    return function() FocusStep(first + zone - 1) end
  end
  return function() FocusEntry(zone) end
end

-- true when pointer zone `zone` is the focused card (a click there acts on it)
local function ZoneIsFocused(zone)
  if zone >= ZONE.tab then
    return false
  end
  if shown.page == PAGE.floors then
    return zones[zone] ~= nil and zones[zone].floor == shown.floor
  elseif PassShown() then
    local _, first = PassPage(shown.step)
    return first + zone - 1 == shown.step
  end
  return zone == shown.entry
end

-- the pointer: a click on a card or a tab focuses it and a click on the focused card acts on it, the wheel moves
-- through the floors
local function PollPointer()
  local event = Kit.poll_pointer(zones)
  if Busy() then
    return
  end
  if type(event.click) == "number" then
    local acts = ZoneIsFocused(event.click)
    ZoneFocus(event.click)()
    if acts then
      Accept()
    end
  end
  if type(event.wheel) == "number" and shown.page == PAGE.floors then
    FocusFloor(shown.floor + event.wheel)
  end
end

-- the tower a floor's match was played from (0-based; none: the towers page), focused on its current floor
local function TakeFocus()
  local tower = tonumber(VRFW.param.get(Tower.param("tower")))
  shown.tower = (tower ~= nil and towers[tower + 1] ~= nil) and tower + 1 or 1
  if tower ~= nil and towers[tower + 1] ~= nil then
    shown.page, shown.floor = PAGE.floors, CurrentFloor(shown.tower)
  end
  ShowTowerEntry(shown.tower)
end

-- ---- the engine's callbacks ----------------------------------------------------------------------------------------

-- the list item without its plates and icons: the anchor shows nothing, a text line only its `on` text
local function BareRow(layer, idx)
  funcLuaMenuCommand(CMD.text, layer, TEXT_ON, "", idx)
  funcLuaMenuCommand(CMD.text, layer, TEXT_OFF, "", idx)
  funcLuaMenuCommand(CMD.text_visible, layer, TEXT_ON, layer == L.text, idx)
  funcLuaMenuCommand(CMD.text_visible, layer, TEXT_OFF, false, idx)
  for _, mesh in ipairs(ROW_MESHES) do
    funcLuaMenuCommand(CMD.mesh_visible, layer, mesh, false, idx)
  end
  funcLuaMenuCommand(CMD.attach_trace, layer, idx, CURSOR_LOCATOR, false)
end

-- How many star layers the pool takes: one per tower of the largest format (so every star of the visible format stays
-- loaded, whichever format is shown), at least one, at most `star_pool_cap` of [config.karma_tower.screen].
local function StarPoolSize()
  local most = 0
  for _, format in ipairs(formats) do
    local count = 0
    for _, group in ipairs(format.groups) do
      for _, entry in ipairs(group.entries) do
        if entry.tower ~= nil then
          count = count + 1
        end
      end
    end
    most = math.max(most, count)
  end
  local cap = layout ~= nil and math.floor(tonumber(layout.star_pool_cap) or 1) or 1
  return math.max(1, math.min(most, cap))
end

-- The star's pool of `size` model cards on the first `size` star layers.
local function OpenStarPool(size)
  local star_layers = {}
  for i = 1, size do
    star_layers[i] = VRFW.crc32(string.format(STAR_LAYER, i))
  end
  L.star = star_layers[1]
  Star = VRFW.model_card.pool({layers = star_layers, backdrop = L.backdrop, hide = {L.retail_background}, log = Log})
  Log("star pool", size, "layer(s)")
end

function OnInit()
  Log = VRFW.logger.new("karma_tower_screen")
  Kit = VRFW.screen_kit.new({log = Log, caps = INSTANCES})
  Tower = VictoryRoadDeluxe.KarmaTower
  -- the root of the mode's own scene fades itself in (docs/framework/modes-hub.md), once the star's model view is up
  fade.pending, fade.at, fade.frame = true, nil, 0
  Tower.enter()
  local read = Tower.screen()
  towers, views = read.towers, {}
  layout = ReadLayout(read.layout)
  state.ready, state.closing, state.fading, over_screen = false, false, false, nil
  formats = layout ~= nil and ReadFormats(read) or {}
  OpenStarPool(StarPoolSize())
  if layout == nil or #towers == 0 then
    Log.warn("no layout or no tower: the mode ends")
    Leave()
    return
  end
  rail = ReadRail()
  OfferActions()
  pass = PassSteps()
  if layout.pass_steps_per_page > INSTANCES[L.art] then
    Log.warn("pass_steps_per_page", layout.pass_steps_per_page, "is more than the", INSTANCES[L.art], "pictures: cut")
    layout.pass_steps_per_page = INSTANCES[L.art]
  end
  TakeFocus()
  Log("open", #towers, "tower(s),", #formats, "format(s), page", shown.page, "tower", shown.tower, "floor", shown.floor)
end

function OnSetupLayer(a1, a2)
  Kit.forget()                  -- a layer that (re)opens has none of the commands sent so far
  if a1 == L.header then
    SetupHeader()
    funcLuaMenuCommand(CMD.open_layer, L.face, 0)
  elseif a1 == L.row or a1 == L.text then
    BareRow(a1, a2)
    state.dirty = state.dirty or a1 == L.text
  elseif INSTANCES[a1] ~= nil then
    state.dirty = true           -- an instance the pool opened: the next Step draws the screen again
  end
end

function OnOpenLayer(a1, a2)
  Kit.forget()
  if fade.pending and fade.at == nil and a1 == L.star and (a2 or 0) == 0 then
    fade.at = fade.frame + ROOT_FADE.settle_frames
  end
  if a1 == L.row and a2 == 0 and layout ~= nil and not state.closing then
    Kit.open_list_anchor(a1, L.cursor)
    Kit.pointer().reset()
    SetButtonGuide()
    DrawAll()
    state.ready = true
  elseif a1 == L.header then
    funcLuaMenuCommand(CMD.text, L.header, L.header_text, Kit.text(T.title), 0)
  elseif a1 == L.guide_line and state.ready then
    DrawGuideLine()
  end
end

-- A key of the anchor: the id comes first or second.
function OnFunction(a1, a2)
  if Busy() then
    return 1
  end
  local move = KEY_MOVES[a1] or KEY_MOVES[a2]
  if move ~= nil then
    move()
  end
  return 1
end

-- The footer's guides answer through their own commands.
function OnEnter(a1)
  if L_KEY_GUIDES[a1] then
    return 1
  end
end

-- Back: from the floors to the towers, from the towers out of the mode.
function OnBack()
  if Busy() then
    return 1
  end
  funcLuaCommand(VRFW.commands.SND_PLAY_SE, SE.back)
  if shown.page == PAGE.floors then
    OpenTowers()
  else
    Leave()
  end
  return 1
end

-- the scene's fade-in: once the star's model view is up, or at the time limit
local function RootFade()
  fade.frame = fade.frame + 1
  if not fade.pending then
    return
  end
  local due = fade.at ~= nil and fade.frame >= fade.at
  if not due and fade.frame < ROOT_FADE.limit_frames then
    return
  end
  fade.pending = false
  VRFW.reset.fade(false, ROOT_FADE.time)
  Log("fade in", due and "(the star's model view is up)" or "(time limit)")
end

-- the mode ends: back to the «Game modes» scene (when the mode is not entered: to the host noted for the way back)
local function EndMode()
  if not VRFW.mode.leave(Tower.MODE) then
    Log.warn("the mode", Tower.MODE, "was not entered: back to the host's scene")
    VRFW.mode.return_to_host()
  end
end

-- frame-calls: own screen: polls the pointer each frame (no engine input event yet); the model cards, the texture loads and the fade step only while one waits, and DrawAll runs only when dirty
function Step()
  Star.step()
  -- the texture loads move on every frame (a picture whose atlas was not in memory yet draws once it is in)
  Kit.settle()
  RootFade()
  if state.closing then
    state.close_frames = state.close_frames + 1
    if state.fading then
      if VRFW.reset.fade_done() or state.close_frames >= WAIT.close_frames then
        state.fading, state.close_frames = false, 0
        Star.hide()
      end
      return
    end
    if Star.released() or state.close_frames >= WAIT.close_frames then
      state.closing = false
      state.ready = false
      EndMode()
    end
    return
  end
  if over_screen ~= nil then
    local ok, err = coroutine.resume(over_screen)
    if not ok then
      Log.warn("the screen's coroutine failed:", tostring(err))
      state.ready = true
      DrawAll()
    end
    if not ok or coroutine.status(over_screen) == "dead" then
      over_screen = nil
    end
    return
  end
  if not state.ready then
    return
  end
  if Tower.resume ~= nil then
    local key = Tower.resume
    Tower.resume = nil
    over_screen = coroutine.create(function() PlayFloor(key) end)
    return
  end
  PollPointer()
  if state.dirty then
    state.dirty = false
    DrawAll()
  elseif Kit.waiting or VRFW.face_icon.pending() then
    state.redraw_frames = state.redraw_frames + 1
    if state.redraw_frames >= WAIT.redraw_frames then
      DrawAll()
    end
  end
end
