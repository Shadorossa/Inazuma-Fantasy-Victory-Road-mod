-- vrfw_daily_board_menu: the missions and the shop of the day of one daily board (its [[VRFW.MenuScreen]] in menu.toml
-- beside this file; docs/framework/daily-board.md), on two tabs. The board is the one VRFW.daily_board.choose set; what
-- the day holds, its points and its prices are the script VM's answer. Draws on the player's events, and when the
-- minutes left change. Layout and sounds: VRFW's options.toml [config.daily_board].
INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")   -- the header helpers

local MOD, CONFIG = "VRFW", "daily_board."
local SCREEN = "vrfw_daily_board_menu"
local TEXT = "vrfw_daily_board_"
local MISSIONS, SHOP = 1, 2                   -- the tabs
-- The quads of the icon pool: each keeps its item from draw to draw.
local ICON_WALLET, ICON_PRIZE, ICON_OFFER, ICON_PRICE = 0, 1, 2, 6

-- The layout: single numbers, boxes {left, top, width, height}, colours {r, g, b} and sounds.
local NUMBERS = {"text_scale", "text_node_x", "text_box", "char_w", "line_h", "least_scale", "priority_veil", "priority_chrome", "priority_panel", "priority_row",
  "priority_part", "priority_mark", "priority_text", "priority_strike", "row_step", "rows_shown", "focus_shift", "card_step", "bought_alpha",
  "clock_steps"}
local BOXES = {"tab_missions", "tab_shop", "key_left", "key_right", "clock", "wallet", "row", "prize", "card", "detail"}
local COLOURS = {"points_colour", "done_colour", "card_focus_colour"}
local SOUNDS = {"sound_move", "sound_tab", "sound_pick", "sound_back", "sound_refused"}

-- What each part takes of the VRFW UI palette: the dark theme's colours or the light mode's.
local ROLE = {veil = "panel_alt", panel = "panel", row = "row", focus = "row_focus", cell = "cell", band = "band",
  focus_text = "band_text", text = "text", dim = "text_dim", gain = "green_text"}
local FALLBACK = {tick = {"square", {0.2, 0.88, 0.29}}}

local S = {}
local Kit, Ptr, Log, Base, L, N = nil, nil, nil, nil, nil, nil
local DrawAll

local function Menu(cmd, ...)
  return VRFW.host.menu_command(cmd, ...)
end

local function Sound(name)
  VRFW.host.command(VRFW.commands.SND_PLAY_SE, L[name])
end

local function T(name, ...)
  return VRFW.text_fold.fill_template(Kit.text(TEXT .. name), ...)
end

local function ItemName(item)
  return tostring(VRFW.host.command(VRFW.commands.GET_ITEM_PARAM, item, 0) or "")
end

local function LoadLayout()
  local function read(name, kind)
    return VRFW.host.config(MOD, CONFIG .. name, kind)
  end
  local out = {}
  for _, name in ipairs(NUMBERS) do
    out[name] = read(name, "number")
  end
  for _, name in ipairs(BOXES) do
    local x, y, w, h = read(name, "number")
    out[name] = {x = x, y = y, w = w, h = h}
  end
  for _, name in ipairs(COLOURS) do
    out[name] = {read(name, "number")}
  end
  for _, name in ipairs(SOUNDS) do
    out[name] = VRFW.crc32(read(name, "string"))
  end
  return out
end

-- ---- what is on the screen ----

-- The missions or the offers: what the open tab lists.
local function List()
  return S.tab == MISSIONS and S.today.missions or S.today.offers
end

local function Selected()
  return S.sel[S.tab]
end

local function Offer()
  return S.tab == SHOP and S.today.offers[Selected()] or nil
end

-- The day id and the time left now, as {day, hours, minutes}.
local function Clock()
  local day, _, _, hours, minutes = VRFW.daily.period("day")
  return {day = day, hours = hours, minutes = minutes}
end

-- Reads the day again; false when no board answers.
local function Load()
  local today = VRFW.daily_board.today()
  if today == nil then
    Log("no daily board to show")
    return false
  end
  S.today, S.clock = today, Clock()
  S.wallet = VRFW.recruit.items(today.currency)
  for _, offer in ipairs(today.offers) do
    offer.title = offer.title or ItemName(offer.item)
  end
  today.prize_title = ItemName(today.prize.item)
  today.currency_title = ItemName(today.currency)
  S.sel[MISSIONS] = math.max(1, math.min(S.sel[MISSIONS], #today.missions))
  S.sel[SHOP] = math.max(1, math.min(S.sel[SHOP], #today.offers))
  return true
end

-- ---- drawing ----

-- The icon of `item`, `side` px wide centred on (x, y), on quad `slot` of the icon pool.
local function Icon(slot, item, x, y, side, alpha)
  local C = VRFW.screen_kit.C
  Kit.item_icon(N.icon, slot, item, x, y, side, side)
  Kit.set(N.icon, slot, "prio", C.SET_PRIO, N.icon, slot, L.priority_mark, true)
  Kit.set(N.icon, slot, "a", C.ALPHA, N.icon, slot, 0, alpha or 1)
  S.icons[slot] = true
end

local function Focus(i)
  if i == Selected() or List()[i] == nil then
    return
  end
  S.sel[S.tab] = i
  Sound("sound_move")
  DrawAll()
end

local function OpenTab(tab)
  if tab == S.tab then
    return
  end
  S.tab = tab
  Sound("sound_tab")
  DrawAll()
end

-- The tab `tab` in box `b`, and the key that goes to it in box `key`.
local function Tab(tab, name, b, key, glyph)
  local open = S.tab == tab
  local colour = open and ROLE.focus or ROLE.cell
  Base.box(colour, b.x, b.y, b.w, b.h, L.priority_row)
  Base.shape("wedge", colour, b.x + b.w + 8, b.y + b.h / 2, 16, b.h, L.priority_row)
  Base.text(T(name), b.x + b.w / 2, b.y + b.h / 2, {scale = 1.2, align = "centre", room = b.w - 30,
    role = open and ROLE.focus_text or ROLE.dim})
  Base.text(Kit.text(glyph), key.x + key.w / 2, key.y + key.h / 2, {scale = 1.2, align = "centre", room = 2 * key.w})
  Base.zone("tab" .. tab, b.x, b.y, b.w, b.h, nil, function() OpenTab(tab) end)
end

local function DrawTop()
  local keys, clock, wallet = VRFW.menu_keys, L.clock, L.wallet
  Tab(MISSIONS, "missions", L.tab_missions, L.key_left, keys.GLYPH_FUNCL1)
  Tab(SHOP, "shop", L.tab_shop, L.key_right, keys.GLYPH_FUNCR1)
  Base.text(T("next_day", string.format("%02d:%02d", S.clock.hours, S.clock.minutes)), clock.x + clock.w,
    clock.y + clock.h / 2, {scale = 1.05, align = "right", room = clock.w})
  Base.box(ROLE.panel, wallet.x, wallet.y, wallet.w, wallet.h, L.priority_row)
  Icon(ICON_WALLET, S.today.currency, wallet.x + wallet.h / 2 + 8, wallet.y + wallet.h / 2, wallet.h - 8)
  Base.text(tostring(S.wallet), wallet.x + wallet.w - 20, wallet.y + wallet.h / 2,
    {scale = 1.3, align = "right", room = wallet.w - wallet.h - 40})
end

-- Mission `i` with its top at y: what to do, how far it is, its points and its tick.
local function Mission(i, y)
  local b, mission, focused = L.row, S.today.missions[i], i == Selected()
  local w, cy = b.w + (focused and L.focus_shift or 0), y + b.h / 2
  local done = mission.progress >= mission.count
  local plate = focused and ROLE.focus or ROLE.row
  local ink = focused and ROLE.focus_text or done and ROLE.dim or ROLE.text
  Base.box(plate, b.x, y, w, b.h, L.priority_row)
  Base.shape("wedge", plate, b.x + w + 8, cy, 16, b.h, L.priority_row)
  Base.text(Kit.format(mission.text, mission.count, mission.players and Kit.text(mission.players)), b.x + 90, cy,
    {scale = 1.1, role = ink, room = b.w - 500, lines = 2})
  local right = b.x + w
  Base.text(string.format("%d / %d", mission.progress, mission.count), right - 320, cy - 8,
    {scale = 1.1, role = ink, align = "centre", room = 150})
  local bar = 150
  Base.box(focused and ROLE.band or ROLE.cell, right - 320 - bar / 2, y + b.h - 26, bar, 8, L.priority_part)
  if mission.progress > 0 then
    Base.box(done and L.done_colour or L.points_colour, right - 320 - bar / 2, y + b.h - 26,
      bar * mission.progress / mission.count, 8, L.priority_mark)
  end
  Base.shape("slant_wide", L.points_colour, right - 160, cy, 124, 52, L.priority_part)
  Base.text(T("points", mission.points), right - 160, cy, {role = ROLE.focus_text, align = "centre", room = 112})
  if done then
    Base.plate("tick", right - 52, cy, 52, 52, L.priority_mark)
  end
  Base.zone("row" .. i, b.x, y, w, b.h, function() Focus(i) end)
end

-- The prize of the day and how many points are left to it.
local function Prize()
  local p, today = L.prize, S.today
  local x, room, points = p.x + p.w / 2, p.w - 60, math.min(today.points, today.goal)
  Base.box(ROLE.panel, p.x, p.y, p.w, p.h, L.priority_panel)
  Base.box(ROLE.band, p.x, p.y, p.w, 70, L.priority_row)
  Base.text(T("prize"), x, p.y + 35, {scale = 1.2, role = ROLE.focus_text, align = "centre", room = room})
  Icon(ICON_PRIZE, today.prize.item, x, p.y + 160, 150)
  Base.text(string.format("%s ×%d", today.prize_title, today.prize.count), x, p.y + 262,
    {scale = 1.1, align = "centre", room = room})
  local left, bar = p.x + 50, p.w - 100
  Base.box(ROLE.cell, left, p.y + 300, bar, 34, L.priority_part)
  if points > 0 then
    Base.box(today.earned and L.done_colour or L.points_colour, left, p.y + 300, bar * points / today.goal, 34, L.priority_mark)
  end
  Base.text(string.format("%d / %d", points, today.goal), x, p.y + 372, {scale = 1.5, align = "centre", room = room})
  local note = S.waits and T("waits") or today.earned and T("earned") or T("missing", today.goal - points)
  Base.text(note, x, p.y + 430, {role = today.earned and not S.waits and ROLE.gain or ROLE.dim, align = "centre", room = room,
    lines = 2})
end

local function DrawMissions()
  local count = #S.today.missions
  local shown = math.min(L.rows_shown, count)
  S.top = math.max(1, Selected() - shown + 1, math.min(S.top, Selected(), count - shown + 1))
  for i = S.top, S.top + shown - 1 do
    Mission(i, L.row.y + (i - S.top) * L.row_step)
  end
  Prize()
end

local Buy

-- The price of `offer` in the band of its card, centred on (x, cy): the shop price crossed out, «>» and what it costs
-- today; one number when nothing is taken off.
local function Price(i, offer, x, cy, focused)
  local ink = focused and ROLE.focus_text or offer.price > S.wallet and ROLE.dim or ROLE.text
  if offer.full <= offer.price then
    Icon(ICON_PRICE + i - 1, S.today.currency, x - 46, cy, 50)
    Base.text(tostring(offer.price), x - 8, cy, {scale = 1.3, room = L.card.w / 2, role = ink})
    return
  end
  local was = focused and ROLE.focus_text or ROLE.dim
  Icon(ICON_PRICE + i - 1, S.today.currency, x - 122, cy, 50)
  local w = Base.text(tostring(offer.full), x - 26, cy, {scale = 1.1, align = "right", room = 70, role = was})
  Base.box(was, x - 26 - w - 5, cy - 2, w + 10, 4, L.priority_strike)
  Base.text(">", x, cy, {scale = 1.1, align = "centre", room = 40, role = ink})
  Base.text(tostring(offer.price), x + 26, cy, {scale = 1.4, room = L.card.w / 2 - 40, role = ink})
end

-- The card of offer `i`: its kind, its icon, its name and its price, or that it is bought.
local function Card(i)
  local offer, focused = S.today.offers[i], i == Selected()
  local b = {x = L.card.x + (i - 1) * L.card_step, y = L.card.y, w = L.card.w, h = L.card.h}
  local x, band = b.x + b.w / 2, 66
  if focused then
    Base.box(L.card_focus_colour, b.x - 6, b.y - 6, b.w + 12, b.h + 12, L.priority_panel)
  end
  Base.box(ROLE.panel, b.x, b.y, b.w, b.h, L.priority_row)
  Base.box(ROLE.band, b.x, b.y, b.w, band, L.priority_part)
  Base.text(Kit.text(offer.name), x, b.y + band / 2, {role = ROLE.focus_text, align = "centre", room = b.w - 40})
  Icon(ICON_OFFER + i - 1, offer.item, x, b.y + 250, 260, offer.bought and L.bought_alpha or 1)
  Base.text(offer.title, x, b.y + b.h - 132, {scale = 1.1, align = "centre", room = b.w - 40, lines = 2})
  local cy = b.y + b.h - band / 2
  Base.box(focused and ROLE.focus or ROLE.cell, b.x, b.y + b.h - band, b.w, band, L.priority_part)
  if offer.bought then
    Base.plate("tick", b.x + 60, cy, 44, 44, L.priority_mark)
    Base.text(T("bought"), x + 20, cy, {scale = 1.1, role = focused and ROLE.focus_text or ROLE.gain, align = "centre",
      room = b.w - 150})
  else
    Price(i, offer, x, cy, focused)
  end
  Base.zone("card" .. i, b.x, b.y, b.w, b.h, function() Focus(i) end, function()
    Focus(i)
    Buy()
  end)
end

local function DrawShop()
  for i = 1, #S.today.offers do
    Card(i)
  end
  local d, offer = L.detail, Offer()
  Base.box(ROLE.panel, d.x, d.y, d.w, d.h, L.priority_panel)
  if offer == nil then
    Base.text(T("empty"), d.x + d.w / 2, d.y + d.h / 2, {scale = 1.1, align = "centre", room = d.w - 60})
    return
  end
  Base.text(offer.title, d.x + 30, d.y + 30, {scale = 1.1, role = ROLE.gain, room = d.w - 620})
  Base.text(T("tomorrow"), d.x + d.w - 30, d.y + 30, {scale = 0.85, role = ROLE.dim, align = "right", room = 540})
  local words = offer.description
  if type(words) ~= "string" or words == "" then
    words = Kit.text(offer.text)
  end
  Base.text(words, d.x + 30, d.y + 86, {scale = 0.95, room = d.w - 60, lines = 2})
end

-- ---- the footer ----

-- Writes the footer again only when its prompts change.
local function UpdateButtonGuide()
  local keys, ids, offer = VRFW.menu_keys, VRFW.name_ids, Offer()
  local buys = offer ~= nil and not offer.bought
  local shown = S.tab .. (buys and ":buy" or "")
  if S.prompts == shown then
    return
  end
  S.prompts = shown
  local prompts = {{text = VRFW.crc32(TEXT .. "change_tab"), icon = VRFW.crc32(TEXT .. "glyph_tabs"), mouse = false}}
  if buys then
    table.insert(prompts, 1, {text = VRFW.crc32(TEXT .. "buy"), icon = keys.GLYPH_ENTER, command = ids.CMD_ENTER})
  end
  VRFW.footer_prompts.set(SCREEN, N.menu, prompts, {guide = N.button_guide})
end

local function DrawNow()
  local before = S.icons
  S.icons = {}
  Base.begin()
  Base.cover(ROLE.veil, L.priority_veil)
  DrawTop()
  if S.tab == MISSIONS then
    DrawMissions()
  else
    DrawShop()
  end
  Base.finish()
  for slot in pairs(before) do
    if not S.icons[slot] then
      Kit.hide_off_screen(N.icon, slot)
    end
  end
  Menu(VRFW.commands.SET_LAYER_VISIBLE, N.cursor, 0, false)
  Menu(VRFW.commands.SET_LAYER_VISIBLE, N.guide_line, 0, false)
  UpdateButtonGuide()
end

function DrawAll()
  Base.safe_draw(DrawNow, Log, function() S.ready, S.lost = false, true end)
end

-- ---- what the player does ----

local function Leave()
  S.ready, S.lost = false, true
end

local function Reload()
  if Load() then
    DrawAll()
  else
    Leave()
  end
end

-- Gives the prizes that wait; answers the window text that names them, or nil.
local function PayPrizes()
  local text
  text, S.waits = VRFW.daily_board.pay()
  return text
end

-- Buys the focused offer, once the player says yes. A day that changed meanwhile sells nothing of the day before.
function Buy()
  local offer, today = Offer(), S.today
  if offer == nil or offer.bought then
    Sound("sound_refused")
    return
  end
  Base.start_task(function()
    if offer.price > S.wallet then
      Sound("sound_refused")
      VRFW.question.notice(T("short", today.currency_title, offer.price, S.wallet))
      return
    end
    Sound("sound_pick")
    if not VRFW.question.ask(T("ask_buy", offer.title, offer.price, today.currency_title)) then
      return
    end
    if Clock().day ~= today.day then
      VRFW.question.notice(T("new_day"))
    else
      local bought, why = VRFW.daily_board.buy(today, offer)
      if not bought then
        Log("not bought:", offer.slot, tostring(why))
        VRFW.question.notice(T(why == "room" and "no_room" or "failed", offer.title))
      end
    end
    Reload()
  end)
end

-- The clock, every clock_steps frames: a new day is read whole, a new minute drawn again.
local function Tick()
  if not S.ready or Base.busy() then
    return
  end
  local now, was = Clock(), S.clock
  if now.day ~= was.day then
    Log("a new day:", now.day)
    Reload()
  elseif now.minutes ~= was.minutes or now.hours ~= was.hours then
    S.clock = now
    DrawAll()
  end
end

-- ---- the screen's callbacks ----

function OnInit()
  Log = VRFW.logger.new("daily_board")
  S = {tab = MISSIONS, sel = {1, 1}, top = 1, icons = {}, ready = false, lost = false,
    waits = false}
  L = LoadLayout()
  local crc = VRFW.crc32
  Base = VRFW.list_screen.new({plate = "vrfw_daily_board_plate", text = "vrfw_daily_board_text"})
  N = Base.names()
  N.menu, N.icon = crc(SCREEN), crc("vrfw_daily_board_icon")
  local function step(tab, by)
    return function()
      if S.tab == tab then
        Focus(Selected() + by)
      end
    end
  end
  N.keys = {
    [crc("VRFW.daily_board_up")] = step(MISSIONS, -1), [crc("VRFW.daily_board_down")] = step(MISSIONS, 1),
    [crc("VRFW.daily_board_left")] = step(SHOP, -1), [crc("VRFW.daily_board_right")] = step(SHOP, 1),
    [crc("VRFW.daily_board_tab_left")] = function() OpenTab(MISSIONS) end,
    [crc("VRFW.daily_board_tab_right")] = function() OpenTab(SHOP) end,
  }
  Kit = VRFW.screen_kit.new({log = Log, art = VRFW.screen_art.get("daily_board"), fallback = FALLBACK, redraw = function()
    if S.ready then
      DrawAll()
    end
  end})
  Ptr = Kit.pointer()
  Base.start(Kit, L)
  VRFW.host.every("VRFW.daily_board.clock", L.clock_steps, Tick)
end

function OnSetupLayer(layer, idx)
  Kit.forget()
  if layer == N.header or layer == N.button_guide or Base.is_footer(layer) then
    Kit.set(layer, idx, "prio", VRFW.screen_kit.C.SET_PRIO, layer, idx, L.priority_chrome, true)   -- over the veil
  end
  if layer == N.header then
    VRFW.top_header.setup(layer, "mode_base02", VRFW.top_header.SAVE_SCREEN_TITLE)
    local today = VRFW.daily_board.today()
    Menu(VRFW.commands.SET_MENU_TEXT_STRING, layer, VRFW.crc32("_text_sub_title02"),
      today ~= nil and Kit.text(today.title) or " ", 0)
    local why = Base.open_pools()
    if why ~= nil then
      Log("open:", why, ": closing")
      S.lost = true
    end
    for i = 0, VRFW.host.layers.count(N.icon) - 1 do
      Menu(VRFW.commands.OPEN_LAYER, N.icon, i)
    end
  elseif layer == N.icon then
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
    local given = PayPrizes()
    if not Load() then
      S.lost = true
      return
    end
    DrawAll()
    Base.ready(Ptr)
    S.ready = not S.lost
    Log("open: day", S.today.day, "points", S.today.points, "missions", #S.today.missions, "offers", #S.today.offers)
    if given ~= nil then
      Base.start_task(function() VRFW.question.notice(given) end)
    end
  elseif layer == N.background or layer == N.guide_line then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, 0, false)
  end
end

-- Accept on the focused offer (a pointer click is handled by its box, in Step).
local function Decide()
  if not S.ready or Base.busy() then
    return
  end
  Kit.key_reported("ENTER")
  if not Ptr.owns() and S.tab == SHOP then
    Buy()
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

-- frame-calls: the pointer only (VRFW.pointer asks the game in a frame with input news); nothing is drawn or read here.
function Step()
  if Base.busy() then
    Base.step_task(Log, Ptr)
  elseif S.lost then
    S.lost = false
    Base.release()
    VRFW.host.command(VRFW.commands.CLOSE_MENU_OBJECT, N.menu)
  elseif S.ready then
    local step = Base.point()
    if step ~= nil then
      Focus(Selected() + step)
    end
  end
end
