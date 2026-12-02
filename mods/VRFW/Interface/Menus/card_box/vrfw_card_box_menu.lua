-- vrfw_card_box_menu: the hidden card box screen (its [[VRFW.MenuScreen]] in Interface/Menus/card_box/menu.toml;
-- docs/framework/card-box.md §4), drawn as the game's player bank in place of the team menu: the top menu's header and
-- button guide (the guide this screen writes, as the bank does), the bank's tab bar, sort bar, list base with a grid of
-- the bank's own list cards, its scroll bar and its bottom row. The pictures are the screen art roles of screen
-- `card_box` (Interface/Menus/ScreenArt/card_box: the bank's own sprites). A opens the sheet of one card, read from its stored
-- record. Only the commands of Characters/Bank/Scripts/card_box.lua: no rule lives here; layout, tabs, sorts and sounds are VRFW's options.toml [config.card_box.menu].
INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")

-- The plain shape and tint of each picture role no mod declares (docs/framework/screen-art.md).
local FALLBACK = {
  tab_bar = {"square", {0.35, 0.55, 0.8}},
  tab = {"square", {0.1, 0.3, 0.95}},
  sort = {"square", {0.25, 0.27, 0.3}},
  sort_icon = {"square", {0.3, 0.85, 0.4}},
  list_base = {"square", {0.2, 0.3, 0.5}},
  card_focus = {"square", {0.3, 0.9, 1}},
  scroll_line = {"square", {0.25, 0.27, 0.3}},
  scroll_thumb = {"square", {0.3, 0.9, 1}},
  total_base = {"square", {0.25, 0.27, 0.3}},
  total_icon = {"square", {0.8, 0.85, 0.95}},
  count_base = {"square", {0.25, 0.27, 0.3}},
  count_icon = {"square", {0.8, 0.85, 0.95}},
  filter = {"square", {0.25, 0.27, 0.3}},
}
local FALLBACK_ANY = {"square", {1, 1, 1}}

-- The text rows the screen reads (mods/VRFW/Characters/Bank/Texts/card_box.toml).
local T = {
  TITLE = "vrfw_card_box_title", HIDDEN = "vrfw_card_box_hidden", CARD = "vrfw_card_box_card",
  POSITION = "vrfw_card_box_position", NO_MATCH = "vrfw_card_box_no_match", SEARCH = "vrfw_card_box_search",
  SEARCH_TITLE = "vrfw_card_box_search_title", SORT = "vrfw_card_box_sort", TAB = "vrfw_card_box_tab",
  KEY_VIEW = "vrfw_card_box_key_view", KEY_SEARCH = "vrfw_card_box_key_search",
  KEY_SORT = "vrfw_card_box_key_sort", KEY_TAB = "vrfw_card_box_key_tab",
  GLYPH_TAB_PREV = "vrfw_card_box_glyph_tab_prev", GLYPH_TAB_NEXT = "vrfw_card_box_glyph_tab_next",
  GLYPH_SORT = "vrfw_card_box_glyph_sort", GLYPH_SEARCH = "vrfw_card_box_glyph_search",
  SHEET_EXPERIENCE = "vrfw_card_box_sheet_experience", SHEET_TRAINED = "vrfw_card_box_sheet_trained",
  SHEET_MOVES = "vrfw_card_box_sheet_moves", SHEET_WORN = "vrfw_card_box_sheet_worn",
  SHEET_EQUIPMENT = "vrfw_card_box_sheet_equipment", SHEET_PASSIVES = "vrfw_card_box_sheet_passives",
  SHEET_NONE = "vrfw_card_box_sheet_none", SHEET_UNREAD = "vrfw_card_box_sheet_unread",
  SHEET_NOTE = "vrfw_card_box_sheet_note", STAT_PREFIX = "vrfw_card_box_stat_",
}

-- The layout numbers the screen draws with: a layout that lacks one is not shown (a draw would stop half way).
local LAYOUT_NUMBERS = {"tabbar_x", "tabbar_y", "tabbar_w", "tabbar_h", "tab_w", "tab_h", "tab_step", "tab_text_dx",
  "tab_dim", "tab_glyph_dx", "sort_x", "sort_y", "sort_w", "sort_h", "sort_icon_w", "sort_icon_h", "sort_text_dx",
  "list_x", "list_y", "list_w", "list_h", "grid_x", "grid_y", "grid_dx", "grid_dy", "grid_cols", "grid_rows", "card_h",
  "focus_w", "focus_h", "scroll_x", "scroll_y", "scroll_w", "scroll_h", "scroll_min_h", "bottom_y", "bottom_h",
  "total_x", "total_w", "total_icon_w", "total_icon_h", "total_text_dx", "count_x", "count_w", "count_icon_w",
  "count_icon_h", "count_text_dx", "filter_x", "filter_w", "filter_text_dx", "sheet_card_x", "sheet_card_y",
  "sheet_card_h", "sheet_x", "sheet_y", "sheet_line_h", "sheet_units", "text_scale", "priority_base", "priority_part",
  "priority_text", "plate_pool", "text_pool", "text_node_x", "guide_offset", "open_wait", "keyboard_wait",
  "search_max", "skill_info_name"}

local S = {
  N = nil,                 -- the layer, node, command and key hashes, made in OnInit
  L = nil,                 -- the layout ([config.card_box.menu])
  owner = nil,             -- the menu whose button guide this screen writes (the game's GUIDE_OWNER parameter); nil = its own
  all = {},                -- the boxed cards, each with its name, folded name and since line
  view = {},               -- the cards of the tab and the search, sorted
  tab = 1, sort = 1, query = nil, query_text = "",
  index = 1, top = 0,      -- the focused card of the view (1 = first) and the first grid row shown (0 = top)
  sheet = nil,             -- the open sheet { entry, lines }, nil on the list
  zones = {},              -- pointer boxes of the last drawing
  used = {plate = 0, text = 0, plate_was = 0, text_was = 0},
  texts = {}, moves = {}, items = {},
  ready = false, closing = false, lost = false, task = nil, cards_wait = false,
}
local Kit, Ptr, Log = nil, nil, nil

local function Menu(cmd, ...)
  return VRFW.host.menu_command(cmd, ...)
end

local function Command(cmd, ...)
  return VRFW.host.command(cmd, ...)
end

local function Sound(id)
  Command(VRFW.commands.SND_PLAY_SE, id)
end

-- Text row `id` with its {key} slots filled from `values`.
local function Text(id, values)
  local s = S.texts[id]
  if s == nil then
    s = Command(VRFW.commands.TEXT_GET, VRFW.crc32(id))
    s = type(s) == "string" and s or id
    S.texts[id] = s
  end
  for key, value in pairs(values or {}) do
    s = s:gsub("{" .. key .. "}", function() return tostring(value) end)
  end
  return s
end

local function Names()
  local crc, L = VRFW.crc32, S.L
  local mesh = {}
  local line = VRFW.screen_kit.TEXT_LINE   -- the save list item's text nodes and row meshes
  for i, name in ipairs(line.ROW_MESHES) do
    mesh[i] = crc(name)
  end
  local fn = {}
  for _, key in ipairs({"up", "down", "left", "right", "tab_prev", "tab_next", "sort", "search"}) do
    fn[crc("VRFW.card_box_" .. key)] = key
  end
  return {
    menu = crc(L.menu), anchor = crc("save01_02_list_item"), header = crc("mainmenu90_01_header"),
    guide_line = crc("mainmenu90_05_content_guide_line01"), cursor = crc("cmn05_01_cursor"),
    button_guide = crc("mainmenu01_06_base_button_guide"), button = crc("mainmenu01_07_button_guide"),
    back_arrow = crc("mainmenu01_10_return_arrow_button_guide"), background = crc("mainmenu90_00_background"),
    plate = crc("vrfw_card_box_plate"), card = crc("team00_01_chara_card_for_list"), text = crc("vrfw_card_box_text"),
    text_on = crc(line.TEXT_ON), text_off = crc(line.TEXT_OFF), row_meshes = mesh, functions = fn,
    keys = {enter = crc("CMD_ENTER"), sort = crc("CMD_FUNC2"), search = crc("CMD_FUNC3"),
      tab = crc("CMD_FUNCL1")},
    sound_move = crc(L.sound_move), sound_pick = crc(L.sound_pick), sound_back = crc(L.sound_back),
    sound_refused = crc(L.sound_refused),
  }
end

-- The layers of this screen never drawn (the header, the guide line), and those the top menu stands in for while it
-- owns the button guide (the background and the button guide).
local function OwnerHidden(layer)
  local N = S.N
  if layer == N.header or layer == N.guide_line then
    return true
  end
  return S.owner ~= nil and (layer == N.background or layer == N.button_guide or layer == N.button
    or layer == N.back_arrow)
end

-- The menu that opened this screen in its place (the game's GUIDE_OWNER parameter, as «Banco» reads it); nil = none.
local function TakeOwner()
  local C, key = VRFW.commands, VRFW.menu_keys.GUIDE_OWNER
  if Command(C.PARAM_HAS, key) ~= true then
    return nil
  end
  local owner = Command(C.PARAM_GET, key)
  Command(C.PARAM_DELETE, key)
  return type(owner) == "number" and owner ~= 0 and owner or nil
end

-- The names of LAYOUT_NUMBERS that `layout` lacks, comma separated; nil when it has them all.
local function MissingLayout(layout)
  local missing = {}
  for _, key in ipairs(LAYOUT_NUMBERS) do
    if type(layout[key]) ~= "number" then
      missing[#missing + 1] = key
    end
  end
  if type(layout.tabs) ~= "table" or #layout.tabs == 0 then missing[#missing + 1] = "tabs" end
  if type(layout.sorts) ~= "table" or #layout.sorts == 0 then missing[#missing + 1] = "sorts" end
  return #missing > 0 and table.concat(missing, ", ") or nil
end

-- The name of card `param` in the game's language (its character's name).
local function NameOf(param)
  local chara = Command(VRFW.commands.PARAM_TO_CHARA, param) or param
  local name = Command(VRFW.commands.CHARA_NAME, chara)
  return type(name) == "string" and name or string.format("%08X", param)
end

-- The line of a card's reason and date (every boxed card is one an option hides).
local function SinceLine(e)
  return Text(T.HIDDEN, {day = string.format("%02d", e.day or 0), month = string.format("%02d", e.month or 0)})
end

local function Load()
  local L = Command(VRFW.commands.VRFW_CARD_BOX_LAYOUT)
  if type(L) ~= "table" then
    return false, "the script side gave no layout"
  end
  local missing = MissingLayout(L)
  if missing ~= nil then
    return false, "[config.card_box.menu] lacks " .. missing
  end
  S.L = L
  local list = Command(VRFW.commands.VRFW_CARD_BOX_LIST)
  S.all = {}
  for _, e in ipairs(type(list) == "table" and list or {}) do
    e.name = NameOf(e.param)
    e.fold = VRFW.text_fold.fold(e.name)
    S.all[#S.all + 1] = e
  end
  return true
end

-- Orders of the sort keys of [config.card_box.menu] sorts; the card id breaks every tie.
local ORDER = {
  since = function(a, b) if a.since ~= b.since then return a.since < b.since end return a.card_id < b.card_id end,
  level = function(a, b) if a.level ~= b.level then return a.level > b.level end return a.card_id < b.card_id end,
  name = function(a, b) if a.fold ~= b.fold then return a.fold < b.fold end return a.card_id < b.card_id end,
  rarity = function(a, b) if a.rarity ~= b.rarity then return a.rarity > b.rarity end return a.card_id < b.card_id end,
}

-- The grid rows shown at once and the cards they hold.
local function PerView()
  return S.L.grid_cols * S.L.grid_rows
end

-- The grid rows the view fills.
local function Rows()
  return math.max(1, math.ceil(#S.view / S.L.grid_cols))
end

local function Focused()
  return S.view[S.index]
end

-- Scrolls the grid so the focused card's row is shown, as the bank's list scrolls one row at a time.
local function FollowFocus()
  local L = S.L
  local row = math.floor((S.index - 1) / L.grid_cols)
  if row < S.top then
    S.top = row
  elseif row >= S.top + L.grid_rows then
    S.top = row - L.grid_rows + 1
  end
  S.top = math.max(0, math.min(S.top, Rows() - L.grid_rows))
end

-- The cards of the tab and the search in the chosen order; the focus stays on the same card when it is still listed.
local function Rebuild()
  local keep = Focused()
  local tab = S.L.tabs[S.tab] or {}
  local reason = type(tab.reason) == "string" and tab.reason ~= "" and tab.reason or nil
  local out = {}
  for _, e in ipairs(S.all) do
    if (reason == nil or e.reason == reason) and (S.query == nil or e.fold:find(S.query, 1, true) ~= nil) then
      out[#out + 1] = e
    end
  end
  table.sort(out, ORDER[S.L.sorts[S.sort]] or ORDER.since)
  S.view, S.index, S.top = out, 1, 0
  for index, e in ipairs(out) do
    if e == keep then
      S.index = index
    end
  end
  FollowFocus()
end

-- How many boxed cards tab `tab` lists (the search left out).
local function TabCount(tab)
  local reason = type(tab.reason) == "string" and tab.reason ~= "" and tab.reason or nil
  local n = 0
  for _, e in ipairs(S.all) do
    if reason == nil or e.reason == reason then n = n + 1 end
  end
  return n
end

-- The name of move `move` (a move id) in the game's language; "" when it has none.
local function MoveName(move)
  if type(move) ~= "number" or move == 0 then return "" end
  if S.moves[move] == nil then
    local name = ""
    local ok, text_id = Command(VRFW.commands.GET_SOCCER_SKILL_INFO, move, S.L.skill_info_name)
    if ok and text_id then
      local s = Command(VRFW.commands.SKILL_NAME, text_id)
      name = type(s) == "string" and s or ""
    end
    S.moves[move] = name
  end
  return S.moves[move]
end

-- The name of item `item`; a move the item teaches is named as that move.
local function ItemName(item, teaches)
  if S.items[item] == nil then
    local name = ""
    if teaches then
      name = MoveName(Command(VRFW.commands.ITEM_TO_SKILL, item))
    end
    if name == "" then
      local s = Command(VRFW.commands.ITEM_PARAM, item, 0)
      name = type(s) == "string" and s or ""
    end
    S.items[item] = name
  end
  return S.items[item]
end

-- Lines «<head> a, b, c» cut to [config.card_box.menu] sheet_units text units each; «<head> —» when `names` is empty.
local function Wrapped(head, names, out)
  local line = head
  local shown = 0
  for _, name in ipairs(names) do
    if name ~= "" then
      local next_line = shown == 0 and (line .. " " .. name) or (line .. ", " .. name)
      if shown > 0 and VRFW.text_fold.units(next_line) > S.L.sheet_units then
        out[#out + 1] = line .. ","
        line, next_line = "", name
      end
      line, shown = next_line, shown + 1
    end
  end
  if shown == 0 then
    line = line .. " " .. Text(T.SHEET_NONE)
  end
  out[#out + 1] = line
end

-- The sheet's lines of card `e` from what its stored record holds (CMND_VRFW_CARD_BOX_SHEET).
local function SheetLines(e)
  local out = {SinceLine(e)}
  local sheet = Command(VRFW.commands.VRFW_CARD_BOX_SHEET, e.card_id)
  if type(sheet) ~= "table" then
    Log("sheet of", e.card_id, "not read:", tostring(sheet))
    out[#out + 1] = Text(T.SHEET_UNREAD)
    return out
  end
  out[#out + 1] = Text(T.SHEET_EXPERIENCE, {n = sheet.experience or 0})
  local trained = {}
  for index, stat in ipairs(S.L.stats or {}) do
    local points = (sheet.trained or {})[index] or 0
    if points ~= 0 then
      trained[#trained + 1] = Text(T.STAT_PREFIX .. stat) .. " " .. (points > 0 and "+" or "") .. tostring(points)
    end
  end
  Wrapped(Text(T.SHEET_TRAINED), trained, out)
  local names = {}
  for _, move in ipairs(sheet.moves or {}) do names[#names + 1] = MoveName(move[1]) end
  Wrapped(Text(T.SHEET_MOVES), names, out)
  names = {}
  for _, item in ipairs(sheet.worn_moves or {}) do names[#names + 1] = ItemName(item, true) end
  Wrapped(Text(T.SHEET_WORN), names, out)
  names = {}
  for _, item in ipairs(sheet.equipment or {}) do names[#names + 1] = ItemName(item, false) end
  Wrapped(Text(T.SHEET_EQUIPMENT), names, out)
  local unlocked = 0
  for _, passive in ipairs(sheet.passives or {}) do
    if passive[2] == true then unlocked = unlocked + 1 end
  end
  out[#out + 1] = Text(T.SHEET_PASSIVES, {n = unlocked, total = #(sheet.passives or {})})
  out[#out + 1] = Text(T.SHEET_NOTE)
  return out
end

-- Draws the next plate of the pool: picture role `role` centred on (x, y), w x h, at draw priority `priority`.
local function Plate(role, x, y, w, h, priority, alpha)
  local N, L = S.N, S.L
  local idx = S.used.plate
  if idx >= L.plate_pool then
    return
  end
  S.used.plate = idx + 1
  Kit.art_quad(N.plate, idx, role, x, y, w, h)
  Kit.set(N.plate, idx, "prio", VRFW.screen_kit.C.SET_PRIO, N.plate, idx, priority, true)
  Kit.set(N.plate, idx, "a", VRFW.screen_kit.C.ALPHA, N.plate, idx, 0, alpha or 1)
end

-- Draws the next text line of the pool, its left edge at x and its middle at y, `scale` times the layout's text size.
local function Line(text, x, y, scale)
  local N, L = S.N, S.L
  local idx = S.used.text
  if idx >= L.text_pool then
    return
  end
  S.used.text = idx + 1
  local size = L.text_scale * (scale or 1)
  Kit.show(N.text, idx)
  Kit.scale(N.text, idx, size, size)
  Menu(VRFW.commands.SET_MENU_TEXT_STRING, N.text, N.text_on, text, idx)
  Menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, N.text, N.text_on, true, idx)
  Menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, N.text, N.text_off, false, idx)
  Kit.set(N.text, idx, "prio", VRFW.screen_kit.C.SET_PRIO, N.text, idx, L.priority_text, true)
  Kit.place(N.text, idx, x - L.text_node_x * size, y)
end

-- True when instance `idx` of layer `layer` is built and open, so commands may address it.
local function Built(layer, idx)
  return Menu(VRFW.commands.IS_EXIST_LAYER, layer) == true and Menu(VRFW.commands.IS_OPEN_LAYER, layer, idx) == true
end

-- Draws card `e` on card instance `idx` centred on (x, y), `size` px high: the bank's list card with its saved level
-- and rarity (with stored_look, exactly that rarity: the card styles left out), no name; hides the instance without a
-- card. Answers false while the card layer is not built and open (Step draws again then).
local function Card(idx, e, x, y, size)
  local N, L = S.N, S.L
  if not Built(N.card, idx) then
    return e == nil
  end
  if e == nil then
    Kit.hide_off_screen(N.card, idx)
    return true
  end
  Kit.show(N.card, idx)
  local drawn = VRFW.player_card.draw(N.card, idx, e.param, x, y, size,
    {level = e.level, rarity = e.rarity, name = false, priority = L.priority_part, stored = L.stored_look == true})
  Kit.forget(N.card, idx, "pos")    -- the card module placed it: the kit's off-screen place is no longer current
  if not drawn then
    Kit.hide_off_screen(N.card, idx)
  end
  return true
end

-- Hides the pool instances the last drawing used and this one did not.
local function HideRest()
  local N, U = S.N, S.used
  for i = U.plate, U.plate_was - 1 do
    Kit.hide_off_screen(N.plate, i)
  end
  for i = U.text, U.text_was - 1 do
    Kit.hide_off_screen(N.text, i)
  end
  U.plate_was, U.text_was = U.plate, U.text
end

-- The bank's tab bar: one tab per tab (the open one lit) with its name and count, the L1 / R1 keys at the bar's ends;
-- the bank's sort bar under it.
local function DrawTabs()
  local L = S.L
  local cy = L.tabbar_y + L.tabbar_h / 2
  Plate("tab_bar", L.tabbar_x + L.tabbar_w / 2, cy, L.tabbar_w, L.tabbar_h, L.priority_base)
  local first = L.tabbar_x + L.tabbar_w / 2 - (#L.tabs - 1) * L.tab_step / 2
  for index, tab in ipairs(L.tabs) do
    local x = first + (index - 1) * L.tab_step
    Plate("tab", x, cy, L.tab_w, L.tab_h, L.priority_part, index == S.tab and 1 or L.tab_dim)
    Line(Text(T.TAB, {name = Text(tostring(tab.text)), n = TabCount(tab)}), x - L.tab_w / 2 + L.tab_text_dx, cy)
    S.zones["tab" .. index] = {x = x, y = cy, hw = L.tab_w / 2, hh = L.tab_h / 2}
  end
  Line(Text(T.GLYPH_TAB_PREV), L.tabbar_x + L.tab_glyph_dx, cy)
  Line(Text(T.GLYPH_TAB_NEXT), L.tabbar_x + L.tabbar_w - L.tab_glyph_dx - L.tab_h, cy)
  local sy = L.sort_y + L.sort_h / 2
  Plate("sort", L.sort_x + L.sort_w / 2, sy, L.sort_w, L.sort_h, L.priority_part)
  Plate("sort_icon", L.sort_x + L.sort_w - L.sort_icon_w, sy, L.sort_icon_w, L.sort_icon_h, L.priority_text)
  local sort = Text(T.SORT, {name = Text("vrfw_card_box_sort_" .. tostring(L.sorts[S.sort]))})
  Line(Text(T.GLYPH_SORT) .. " " .. sort, L.sort_x + L.sort_text_dx, sy)
end

-- The scroll bar of the list: the thumb's height is the share of rows shown, its place the first row shown.
local function DrawScroll()
  local L = S.L
  local rows = Rows()
  Plate("scroll_line", L.scroll_x, L.scroll_y + L.scroll_h / 2, L.scroll_w, L.scroll_h, L.priority_part)
  local h = math.max(L.scroll_min_h, L.scroll_h * math.min(1, L.grid_rows / rows))
  local span = rows - L.grid_rows
  local y = L.scroll_y + (span > 0 and (L.scroll_h - h) * S.top / span or 0)
  Plate("scroll_thumb", L.scroll_x, y + h / 2, L.scroll_w, h, L.priority_text)
end

-- The bank's bottom row: the box's total (left), the focused card's place in the list (middle), the search (right).
local function DrawBottom()
  local L = S.L
  local y = L.bottom_y
  Plate("total_base", L.total_x + L.total_w / 2, y, L.total_w, L.bottom_h, L.priority_part)
  Plate("total_icon", L.total_x + L.total_icon_w, y, L.total_icon_w, L.total_icon_h, L.priority_text)
  Line(Text(T.TITLE, {n = #S.all}), L.total_x + L.total_text_dx, y)
  Plate("count_base", L.count_x + L.count_w / 2, y, L.count_w, L.bottom_h, L.priority_part)
  Plate("count_icon", L.count_x + L.count_icon_w, y, L.count_icon_w, L.count_icon_h, L.priority_text)
  Line(Text(T.POSITION, {n = #S.view > 0 and S.index or 0, total = #S.view}), L.count_x + L.count_text_dx, y)
  Plate("filter", L.filter_x + L.filter_w / 2, y, L.filter_w, L.bottom_h, L.priority_part)
  local search = S.query ~= nil and Text(T.SEARCH, {text = S.query_text}) or Text(T.KEY_SEARCH)
  Line(Text(T.GLYPH_SEARCH) .. " " .. search, L.filter_x + L.filter_text_dx, y)
end

-- The grid of the rows shown and the focus frame on the focused card.
local function DrawGrid()
  local L, ready = S.L, true
  for slot = 1, PerView() do
    local index = S.top * L.grid_cols + slot
    local e = S.view[index]
    local col, row = (slot - 1) % L.grid_cols, math.floor((slot - 1) / L.grid_cols)
    local x, y = L.grid_x + col * L.grid_dx, L.grid_y + row * L.grid_dy
    ready = Card(slot - 1, e, x, y, L.card_h) and ready
    if e ~= nil then
      if index == S.index then
        Plate("card_focus", x, y, L.focus_w, L.focus_h, L.priority_text)
      end
      S.zones["row" .. slot] = {x = x, y = y, hw = L.grid_dx / 2, hh = L.grid_dy / 2}
    end
  end
  if #S.view == 0 then
    Line(Text(T.NO_MATCH), L.sheet_x, L.sheet_y)
  end
  return ready
end

-- The sheet of one card on the list base: the card at its left, its name and its record's lines at its right.
local function DrawSheet()
  local L = S.L
  for slot = 2, PerView() do
    Card(slot - 1, nil)
  end
  local e = S.sheet.entry
  local ready = Card(0, e, L.sheet_card_x, L.sheet_card_y, L.sheet_card_h)
  Line(Text(T.CARD, {name = e.name, level = e.level}), L.sheet_x, L.sheet_y)
  for index, line in ipairs(S.sheet.lines) do
    Line(line, L.sheet_x, L.sheet_y + index * L.sheet_line_h)
  end
  return ready
end

local function DrawNow()
  local L = S.L
  Kit.begin()
  S.used.plate, S.used.text, S.zones = 0, 0, {}
  DrawTabs()
  Plate("list_base", L.list_x + L.list_w / 2, L.list_y + L.list_h / 2, L.list_w, L.list_h, L.priority_base)
  local ready
  if S.sheet ~= nil then
    ready = DrawSheet()
  else
    ready = DrawGrid()
    DrawScroll()
  end
  DrawBottom()
  S.cards_wait = not ready
  HideRest()
  Menu(VRFW.commands.SET_LAYER_VISIBLE, S.N.cursor, 0, false)
end

-- Draws the screen; a draw that fails is logged and closes the screen on the next frame (Step), so a fault never
-- leaves it on screen without input.
local function Draw()
  local ok, why = pcall(DrawNow)
  if not ok then
    Log("draw failed: closing:", tostring(why))
    S.ready, S.lost = false, true
  end
end

-- The footer: the game's button guide with this screen's keys only, in the top menu's guide when it opened the screen
-- in its place (as «Banco» writes it), else in its own; Back is the game's return arrow guide.
local function UpdateButtonGuide()
  local N, L, crc, K = S.N, S.L, VRFW.crc32, VRFW.menu_keys
  local texts, glyphs, keys = {}, {}, {}
  local function add(text, glyph, key)
    texts[#texts + 1], glyphs[#glyphs + 1], keys[#keys + 1] = crc(text), glyph, key
  end
  if S.sheet == nil then
    add(T.KEY_VIEW, K.GLYPH_ENTER, N.keys.enter)
    add(T.KEY_TAB, K.GLYPH_FUNCL1, N.keys.tab)
    add(T.KEY_SORT, K.GLYPH_FUNC2, N.keys.sort)
    add(T.KEY_SEARCH, K.GLYPH_FUNC3, N.keys.search)
  end
  local offsets = {}
  for i = 1, #texts do offsets[i] = L.guide_offset end
  local menu = S.owner or N.menu
  Menu(VRFW.commands.GUIDE_TEXTS, menu, N.button_guide, texts, glyphs, offsets, {}, {})
  Menu(VRFW.commands.GUIDE_KEYS, menu, N.button_guide, keys)
end

local function Refused()
  Sound(S.N.sound_refused)
end

-- Focuses the card at grid place `slot` of the rows shown.
local function Select(slot)
  local index = S.top * S.L.grid_cols + slot
  if slot < 1 or slot > PerView() or index > #S.view or index == S.index then
    return
  end
  S.index = index
  Sound(S.N.sound_move)
  Draw()
end

-- Moves the focus `delta` cards (one row = grid_cols); the grid scrolls to keep it shown.
local function MoveBy(delta)
  local index = S.index + delta
  if index < 1 or index > #S.view then
    return
  end
  S.index = index
  FollowFocus()
  Sound(S.N.sound_move)
  Draw()
end

-- Scrolls the rows shown by `rows`, the focus moving with them (the mouse wheel).
local function ScrollBy(rows)
  local L = S.L
  local top = math.max(0, math.min(S.top + rows, Rows() - L.grid_rows))
  if top == S.top then
    return
  end
  S.index = math.max(1, math.min(#S.view, S.index + (top - S.top) * L.grid_cols))
  S.top = top
  Sound(S.N.sound_move)
  Draw()
end

local function Tab(index)
  local count = #S.L.tabs
  S.tab = (index - 1) % count + 1
  Rebuild()
  Sound(S.N.sound_move)
  Draw()
end

local function NextSort()
  S.sort = S.sort % #S.L.sorts + 1
  Rebuild()
  Sound(S.N.sound_move)
  Draw()
end

local function OpenSheet()
  local e = Focused()
  if e == nil then
    Refused()
    return
  end
  Sound(S.N.sound_pick)
  S.sheet = {entry = e, lines = SheetLines(e)}
  UpdateButtonGuide()
  Draw()
end

local function CloseSheet()
  Sound(S.N.sound_back)
  S.sheet = nil
  UpdateButtonGuide()
  Draw()
end

-- The game's text keyboard over this screen; answers the typed text, or nil when it did not open.
local function AskText(initial)
  local C, L = VRFW.commands, S.L
  if Command(C.KEYBOARD_BUSY) == true then
    return nil
  end
  Command(C.KEYBOARD_OPEN, 0, initial, VRFW.crc32(T.SEARCH_TITLE), 0, L.search_max, 0, 0, 0, 0, 0, 0, true, true, 1)
  local opened = false
  for _ = 1, L.keyboard_wait do
    if Command(C.KEYBOARD_BUSY) == true then
      opened = true
      break
    end
    coroutine.yield()
  end
  if not opened then
    return nil
  end
  local typed = initial
  while Command(C.KEYBOARD_BUSY) == true do
    local live = Command(C.KEYBOARD_TEXT)   -- the live text: the final answer alone is not reliable
    if type(live) == "string" then typed = live end
    coroutine.yield()
  end
  local text = Command(C.KEYBOARD_TEXT)
  return (type(text) == "string" and text ~= "") and text or typed
end

-- The name search: an empty text clears it; a text no card matches keeps the list as it was.
local function SearchTask()
  Sound(S.N.sound_pick)
  local text = VRFW.menu_input.while_off(S.N.menu, AskText, S.query_text)
  coroutine.yield()            -- the key that closed the keyboard is not seen by the list
  if type(text) ~= "string" then
    Log("search: the keyboard did not open")
    return
  end
  local query = VRFW.text_fold.fold(text)
  if query == "" then
    S.query, S.query_text = nil, ""
  else
    S.query, S.query_text = query, text
  end
  Rebuild()
  if #S.view == 0 and S.query ~= nil then
    Refused()
  end
  Log("search", tostring(S.query), "found", #S.view)
end

local function Run(task, ...)
  if S.task ~= nil then return end
  local args = table.pack(...)
  S.task = coroutine.create(function() task(table.unpack(args, 1, args.n)) end)
end

local function TaskStep()
  if S.task == nil then return end
  local ok, why = coroutine.resume(S.task)
  if not ok then
    Log("task failed:", tostring(why))
  end
  if ok and coroutine.status(S.task) ~= "dead" then return end
  S.task = nil
  Ptr.reset()                  -- a button still held from the windows is no click
  UpdateButtonGuide()
  Draw()
end

local function Leave()
  Sound(S.N.sound_back)
  Log("back")
  S.ready, S.closing = false, true
end

local function CloseNow()
  S.closing = false
  Menu(VRFW.commands.SET_ENABLE_FREE_CURSOR_FOR_VIRTUAL_MOUSE, true, false, true)
  Command(VRFW.commands.CLOSE_MENU_OBJECT, S.N.menu)
  Log("closed")
end

-- A screen with no layout closes itself at once.
local function CloseLost()
  S.lost = false
  local name = VRFW.host.script()
  if type(name) == "string" then
    Command(VRFW.commands.CLOSE_MENU_OBJECT, VRFW.crc32(name))
  end
end

local ACTIONS = {
  up = function() if S.sheet == nil then MoveBy(-S.L.grid_cols) end end,
  down = function() if S.sheet == nil then MoveBy(S.L.grid_cols) end end,
  left = function() if S.sheet == nil then MoveBy(-1) end end,
  right = function() if S.sheet == nil then MoveBy(1) end end,
  tab_prev = function() if S.sheet == nil then Tab(S.tab - 1) end end,
  tab_next = function() if S.sheet == nil then Tab(S.tab + 1) end end,
  sort = function() if S.sheet == nil then NextSort() end end,
  search = function() if S.sheet == nil then Run(SearchTask) end end,
}

-- Accept on the focused card opens its sheet; on the sheet it goes back to the list.
local function Accept()
  if S.sheet ~= nil then
    CloseSheet()
  else
    OpenSheet()
  end
end

-- One frame of the pointer: hovering a card focuses it, a click opens it; a click on a tab shows that tab; the wheel
-- scrolls the list.
local function PollPointer()
  local ev = Kit.poll_pointer(S.zones)
  if not S.ready or S.task ~= nil then
    return
  end
  local hover = type(ev.hover) == "string" and ev.hover:match("^row(%d+)$")
  if hover ~= nil and S.sheet == nil then
    Select(tonumber(hover))
  end
  local click = type(ev.click) == "string" and ev.click or nil
  if click ~= nil then
    Kit.key_reported("ENTER")
    local row, tab = click:match("^row(%d+)$"), click:match("^tab(%d+)$")
    if tab ~= nil then
      if S.sheet ~= nil then
        S.sheet = nil
        UpdateButtonGuide()
      end
      Tab(tonumber(tab))
    elseif row ~= nil and S.sheet == nil then
      Select(tonumber(row))
      OpenSheet()
    end
  elseif type(ev.wheel) == "number" and S.sheet == nil then
    ScrollBy(ev.wheel < 0 and -1 or 1)
  end
end

-- The pool layers' instances are opened once the header layer opens (the screen's first layer).
-- Draws again once the textures a drawing waited for are in (the screen kit's redraw), while the screen is open.
local function DrawWhenOpen()
  if S.ready and not S.lost and not S.closing then
    Draw()
  end
end

local function OpenPools()
  local N, L = S.N, S.L
  for i = 0, L.plate_pool - 1 do
    Menu(VRFW.commands.OPEN_LAYER, N.plate, i)
  end
  for i = 0, L.text_pool - 1 do
    Menu(VRFW.commands.OPEN_LAYER, N.text, i)
  end
  for i = 0, PerView() - 1 do
    Menu(VRFW.commands.OPEN_LAYER, N.card, i)
  end
end

-- A text line of the pool, or the input anchor: no text, no row look, no cursor trace.
local function BlankListItem(layer, idx)
  local N = S.N
  Menu(VRFW.commands.SET_MENU_TEXT_STRING, layer, N.text_on, "", idx)
  Menu(VRFW.commands.SET_MENU_TEXT_STRING, layer, N.text_off, "", idx)
  Menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, layer, N.text_on, false, idx)
  Menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, layer, N.text_off, false, idx)
  for _, mesh in ipairs(N.row_meshes) do
    Menu(VRFW.commands.SET_MESH_VISIBLE, layer, mesh, false, idx)
  end
end

function OnInit()
  Log = VRFW.logger.new("card_box_menu")
  S.ready, S.closing, S.zones, S.sheet, S.task = false, false, {}, nil, nil
  S.owner = TakeOwner()
  local ok, why = Load()
  if not ok then
    Log("open:", why, ": closing")
    S.N, S.lost = nil, true
    return
  end
  S.N = Names()
  S.tab, S.sort, S.query, S.query_text, S.index, S.top = 1, 1, nil, "", 1, 0
  Rebuild()
  Kit = VRFW.screen_kit.new({log = Log, art = VRFW.screen_art.get(S.L.art), fallback = FALLBACK,
    fallback_any = FALLBACK_ANY, redraw = DrawWhenOpen})
  Ptr = Kit.pointer()
  for _, path in ipairs(VRFW.screen_art.atlases(S.L.art)) do
    Kit.texture(path)
  end
  S.used = {plate = 0, text = 0, plate_was = S.L.plate_pool, text_was = S.L.text_pool}
  VRFW.player_card.forget(S.N.card)
  Log("open", #S.all, "card(s)", S.owner ~= nil and "in place of the team menu" or "on its own")
end

function OnSetupLayer(layer, idx)
  local N = S.N
  if N == nil then
    return
  end
  Kit.forget()
  if OwnerHidden(layer) then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, idx or 0, false)
  end
  if layer == N.header then
    OpenPools()
  elseif layer == N.anchor or layer == N.text then
    BlankListItem(layer, idx)
    Menu(VRFW.commands.SET_LAYER_ATTACH_LOCATOR_TRACE, layer, idx, VRFW.screen_kit.CURSOR_LOCATOR, false)
    if layer == N.text then
      Kit.hide_off_screen(layer, idx)
    end
  elseif layer == N.plate then
    Kit.hide_off_screen(layer, idx)
  elseif layer == N.card then
    VRFW.player_card.forget(layer, idx)
    Kit.hide_off_screen(layer, idx)
  elseif layer == N.button_guide and S.owner == nil then
    UpdateButtonGuide()
  end
end

function OnOpenLayer(layer, idx)
  local N = S.N
  if N == nil then
    return
  end
  Kit.forget()
  if OwnerHidden(layer) then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, idx or 0, false)
  end
  if layer == N.anchor and idx == 0 then
    Kit.open_list_anchor(layer, N.cursor, VRFW.screen_kit.CURSOR_LOCATOR)
    UpdateButtonGuide()
    Draw()
    Ptr.reset()
    Menu(VRFW.commands.SET_ENABLE_FREE_CURSOR_FOR_VIRTUAL_MOUSE, true, false, true)
    S.ready = true
  end
end

local function OnAccept()
  if not S.ready or S.task ~= nil then
    return
  end
  Kit.key_reported("ENTER")
  if not Ptr.owns() then
    Accept()
  end
end

function OnDecideFocus()
  OnAccept()
end

function OnEnter(layer)
  local N = S.N
  if N ~= nil and (layer == N.button or layer == N.back_arrow) then
    return 1
  end
  OnAccept()
end

function OnFunction(a1, a2)
  local N = S.N
  if N == nil or not S.ready or S.task ~= nil then
    return 1
  end
  local key = N.functions[a1] or N.functions[a2]
  if key ~= nil then
    Ptr.key_step()
    ACTIONS[key]()
  end
  return 1
end

function OnBack()
  if not S.ready or S.task ~= nil then
    return 1
  end
  if S.sheet ~= nil then
    CloseSheet()
  else
    Leave()
  end
  return 1
end

function Step()
  if S.lost then
    CloseLost()
    return
  end
  if S.closing then
    CloseNow()
    return
  end
  if not S.ready then
    return
  end
  TaskStep()
  if S.cards_wait then
    Draw()
  end
  PollPointer()
end
