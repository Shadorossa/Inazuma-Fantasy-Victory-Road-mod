-- vrfw: order = 1070
-- The days of the advent calendar with a picture of their own (type VRFW.AdventCalendar.Day, docs/framework/mod-layout-v2.md
-- section 9k): after the game fills a small cell, the cell of a declared day shows the picture where the ribbon of its
-- gift box goes. The game puts its own ribbon back when it gives the cell to another day.
-- A day that names a player (`card`) also shows him in the card at the foot when the cursor comes to it, claimed or not,
-- in the form the game keeps for its big cards: that form's pictures are written again at each big card, while the form
-- of the prizes keeps the last icon it drew. Such a day gives its player and no prize (owner 2026-12-27): the game's roll
-- of that day answers nothing, by a press on the cell or by «receive all». The menu feed VRFW.advent_claimed tells the
-- calendar's Lua which player was claimed ({ count, card }); the mod that declares the day signs him.
-- A big card of a mod (`[[add.card]]` of type VRFW.AdventCalendar) shows its `title` and `description` in the card at the
-- foot: the game would draw the title of its own table over the picture of the card as well.

local List = require "lib/advent_list"
local D = VRFW.declarations
local Memory = VRFW.memory
local crc = VRFW.crc32

local TYPE, CALENDAR_TYPE = "VRFW.AdventCalendar.Day", "VRFW.AdventCalendar"
local HOOK, FOCUS_HOOK = "AdventDays.SmallCell", "AdventDays.CellFocus"
local CARD_HOOK = "AdventMonths.CardFocus"
local PRESS_HOOK, ALL_HOOK = "AdventDays.CellPress", "AdventDays.ReceiveAll"
local ROLL_HOOK, PRIZE_HOOK = "AdventDays.PrizeRoll", "AdventDays.DayPrize"
local CLAIMED_FEED = "VRFW.advent_claimed"

-- CMenuAdventCalendar: its 60 small cells and the cell under the cursor.
local CELL_COUNT = 60
local FOCUS_LAYER, FOCUS_CELL = 0x55C, 0x560

-- The names inside the cell's layer (calendar01_10).
local LAYER = 0x68332988
local BIG_CARD_LAYER = 0x13DE97E8                -- calendar01_12_box_update
local RIBBON = crc("box_top_ribbon_s01")          -- the texture slot of the ribbon
local RIBBON_MESH = crc("_box_top_ribbon_s01")
local BOX_NODE, SPECIAL_BOX_NODE = crc("_pos_box01"), crc("_pos_box02")

-- The card at the foot (calendar01_40): what it shows of a prize, what it shows of a big card, its two texts.
local FOOT = 0x3165F429                          -- calendar01_40_detail_info
local PRIZE_NODE, BIG_CARD_NODE = crc("_pos_win01"), crc("_pos_win02")
local ICON, BANNER = crc("win_icon_chronicle01"), crc("box_win_update_img_dmy01")
local NAME_TEXT, INFO_TEXT = crc("_text_box_win01"), crc("_text_box_win02")
local OPEN = crc("Open")
local MENU_BIT = 7                               -- the bit of the hide mask the game's menus use
local LAYER_NODE, LAYER_OBJECT = 0x10, 0x20      -- null until the layer is loaded
local TEXT_SIZE = 512

local info, warn = VRFW.logger("advent_days")

local cards = {}         -- year * 10000 + month * 100 + day -> { title, description } of a mod's big card
local days = {}          -- year * 10000 + month * 100 + day -> { atlas, sprite, player = nil | { card, info, icon, banner } }

local pressed, rolled    -- the player's day the game is claiming, and whether its prize was rolled
local opening            -- the player claimed by a press, told once his cell ended opening
local told = 0           -- how many players the feed told

-- The date of cell `cell` of layer `layer`, as the keys of `days`.
local function date_of(menu, layer, cell)
  local number, day = List.date(menu, layer, cell)
  if not number then
    return nil
  end
  local year, month = List.year_month(number)
  return year * 10000 + month * 100 + day
end

local function layer_of(menu, hash, instance)
  local name = Memory.buffer("advent_days.layer", 8)
  Memory.write("u32", name, hash)
  local layer = VRFW.call("AdventDays.LayerFind", menu, name, instance)
  return layer and layer ~= 0 and layer or nil
end

-- Puts the picture of its day on small cell `cell`.
local function draw_cell(menu, cell, picture)
  local layer = layer_of(menu, LAYER, cell)
  if not layer then
    return
  end
  VRFW.call("AdventDays.ShowNode", layer, BOX_NODE, 1)
  VRFW.call("AdventDays.ShowNode", layer, SPECIAL_BOX_NODE, 0)
  VRFW.call("AdventDays.SetSprite", layer, picture.atlas, picture.sprite, RIBBON, 0, 1)
  VRFW.call("AdventDays.ShowMesh", layer, RIBBON_MESH, 1)
end

local function on_filled(ev)
  local menu, cell = ev.args[1], ev.args[2]
  if not menu or menu == 0 or not cell or cell >= CELL_COUNT then
    return nil
  end
  local picture = days[date_of(menu, LAYER, cell)]
  if picture then
    draw_cell(menu, cell, picture)
  end
  return nil
end

-- The small cell under the cursor and its picture; nil on any other cell.
local function cell_under_cursor(menu)
  if not menu or menu == 0 or Memory.read("u32", menu + FOCUS_LAYER) ~= LAYER then
    return nil
  end
  local cell = Memory.read("u32", menu + FOCUS_CELL)
  if not cell or cell >= CELL_COUNT then
    return nil
  end
  return cell, days[date_of(menu, cell)]
end

local function tell(player)
  told = told + 1
  VRFW.menu_feed.set(CLAIMED_FEED, { told, crc(player.card) })
end

local function on_press(ev)
  local cell, picture = cell_under_cursor(ev.args[1])
  pressed, rolled = cell and picture and picture.player or nil, false
  return nil
end

local function on_pressed()
  if pressed and rolled then
    opening = pressed
  end
  pressed = nil
  return nil
end

local function on_rolled(ev)
  if pressed and ev.args[2] and ev.args[2] ~= 0 then
    rolled = true
    Memory.write("u32", ev.args[2], 0)
  end
  return nil
end

-- «Receive all» would give a prize for a player's day: the day is claimed here first, so the game passes over it.
local function on_receive_all(ev)
  local menu = ev.args[1]
  if not menu or menu == 0 then
    return nil
  end
  local today, today_day = List.today(menu)
  for _, m in ipairs(List.shown_months()) do
    if m.number <= today then
      local year, month = List.year_month(m.number)
      local claimed = List.claimed(m.at)
      local now = claimed
      for day = 1, m.number == today and today_day or List.days(m.number) do
        local picture = days[year * 10000 + month * 100 + day]
        if picture and picture.player and bit32.extract(now, day) == 0 then
          now = bit32.replace(now, 1, day)
          tell(picture.player)
        end
      end
      if now ~= claimed then
        List.set_claimed(m.at, now)
      end
    end
  end
  return nil
end

-- The card at the foot asks what a claimed day gave: a player's day no item, so its icon never loads over him.
local function on_day_prize(ev)
  local out, year, month, day = ev.args[2], ev.args[3], ev.args[4], ev.args[5]
  local picture = days[year * 10000 + month * 100 + day]
  if picture and picture.player and out and out ~= 0 then
    Memory.write("u32", out, 0)
  end
  return nil
end

local function write_text(layer, box, text)
  local at = VRFW.call("AdventDays.FindText", layer, box)
  if not at or at == 0 then
    return
  end
  local buffer = Memory.buffer("advent_days.text", TEXT_SIZE)
  Memory.write_bytes(buffer, text:sub(1, TEXT_SIZE - 1) .. "\0")
  VRFW.call("AdventDays.SetText", at, buffer, 0)
end

-- The cursor came to a cell: the game showed the prize of its day, or hid the card.
local function on_focused(ev)
  local menu = ev.args[1]
  local cell, picture = cell_under_cursor(menu)
  local player = picture and picture.player
  if player and opening == player then
    opening = nil
    draw_cell(menu, cell, picture)
    tell(player)
  end
  local foot = player and layer_of(menu, FOOT, 0)
  if not foot or (Memory.read("ptr", foot + LAYER_NODE) or 0) == 0 or (Memory.read("ptr", foot + LAYER_OBJECT) or 0) == 0 then
    return nil
  end
  VRFW.call("AdventDays.MotionReset", foot, OPEN, 0)
  VRFW.call("AdventDays.MotionPlay", foot, OPEN, 0, 0)
  VRFW.call("AdventDays.ShowLayer", foot, 1, 1, MENU_BIT)
  VRFW.call("AdventDays.ShowNode", foot, PRIZE_NODE, 0)
  VRFW.call("AdventDays.ShowNode", foot, BIG_CARD_NODE, 1)
  VRFW.call("AdventDays.SetSprite", foot, picture.atlas, player.icon, ICON, 0, 1)
  VRFW.call("AdventDays.SetSprite", foot, picture.atlas, player.banner, BANNER, 0, 1)
  write_text(foot, NAME_TEXT, VRFW.names.shown_card_name(player.card))
  write_text(foot, INFO_TEXT, player.info and VRFW.text(player.info) or "")
  return nil
end

-- The cursor came to a big card: the game opened the card at the foot with the texts of its table, none for a mod's card.
local function on_card(ev)
  local menu, cell = ev.args[1], ev.args[2]
  if not menu or menu == 0 or not cell or cell == 0 or Memory.read("u32", cell) ~= BIG_CARD_LAYER then
    return nil
  end
  local card = cards[date_of(menu, BIG_CARD_LAYER, Memory.read("u32", cell + 4))]
  local foot = card and layer_of(menu, FOOT, 0)
  if foot then
    write_text(foot, NAME_TEXT, card.title and VRFW.text(card.title) or "")
    write_text(foot, INFO_TEXT, card.description and VRFW.text(card.description) or "")
  end
  return nil
end

-- What the card at the foot shows of day record `d`, nil for its prize as the game shows it.
local function player_of(d)
  local v = d.v
  if v.card == nil then
    return nil
  end
  if v.icon == nil or v.banner == nil then
    warn(d.where .. ": `card` needs `icon` and `banner`: the card at the foot keeps the prize")
    return nil
  end
  return { card = v.card, info = v.description, icon = crc(v.icon), banner = crc(v.banner) }
end

local function detour(name, kept)
  local ok, done, e = pcall(VRFW.hook.apply, name)
  if ok and done == true then
    return true
  end
  warn(string.format("detour %s not installed (%s): %s", name, tostring(ok and e or done), kept))
  return false
end

-- The key of `days` for the date `date` ("2026-12-30"), nil for any other text.
local function date_key(date)
  local year, month, day = tostring(date):match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
  return year and year * 10000 + month * 100 + day or nil
end

-- Reads the big cards with a title or a description; whether there is one and the card at the foot can show it.
local function start_cards()
  local schema, why = D.schema(CALENDAR_TYPE)
  if not schema then
    warn(why .. ": the big cards of the calendar show no text")
    return false
  end
  for _, d in ipairs((D.load(schema, warn))) do
    for _, card in ipairs(d.v.card or {}) do
      local key = (card.title or card.description) and date_key(card.date)
      if key then cards[key] = card end
    end
  end
  return next(cards) ~= nil and detour(CARD_HOOK, "the big cards of the calendar show no text")
end

-- Whether the cells, and whether the card at the foot, have something to show.
local function start()
  local schema, why = D.schema(TYPE)
  if not schema then
    warn(why .. ": the calendar's days keep their gift boxes")
    return false, false, false
  end
  local count, players = 0, 0
  for _, d in ipairs((D.load(schema, warn))) do
    local key = date_key(d.v.date)
    if key then
      days[key] = { atlas = crc(d.v.atlas), sprite = crc(d.v.sprite), player = player_of(d) }
      count = count + 1
      players = players + (d.v.card ~= nil and 1 or 0)
    else
      warn(string.format('%s: `date` is a day such as "2026-12-30": left out', d.where))
    end
  end
  if count == 0 then
    info("off: no mod gives a day of the advent calendar a picture")
    return false, false, false
  end
  info(string.format("%d day(s) of the advent calendar with a picture, %d of a player", count, players))
  local drawn = detour(HOOK, "the calendar's days keep their gift boxes")
  if players == 0 then
    return drawn, false, false
  end
  local foot = detour(FOCUS_HOOK, "the card at the foot shows no player")
  local gives = foot
  for _, name in ipairs({ PRESS_HOOK, ALL_HOOK, ROLL_HOOK, PRIZE_HOOK }) do
    gives = gives and detour(name, "the day of a player gives a prize too")
  end
  return drawn, foot, gives
end

if start_cards() then
  VRFW.on("hook:" .. CARD_HOOK .. ":post", on_card)
end
local cells, foot, gives = start()
if cells then
  VRFW.on("hook:" .. HOOK .. ":post", on_filled)
end
if foot then
  VRFW.on("hook:" .. FOCUS_HOOK .. ":post", on_focused)
end
if gives then
  VRFW.on("hook:" .. PRESS_HOOK .. ":pre", on_press)
  VRFW.on("hook:" .. PRESS_HOOK .. ":post", on_pressed)
  VRFW.on("hook:" .. ROLL_HOOK .. ":post", on_rolled)
  VRFW.on("hook:" .. ALL_HOOK .. ":pre", on_receive_all)
  VRFW.on("hook:" .. PRIZE_HOOK .. ":post", on_day_prize)
end
