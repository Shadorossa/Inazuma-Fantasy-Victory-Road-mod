-- Internal: state of the title row buttons.


local TR = {
  HOST = "title_menu_2.upper",
  LOWER_HOST = "title_menu_2.lower",
  UPPER = VRFW.name_ids.title00_07_item_button_upper,
  LOWER = 3873872512,       -- title00_07_item_button_lower
  NEW_LOCATOR = 3197173936, -- _pos_atc_new01: where a button carries the blue "!"
  NEW_POSITION = 2,         -- the lower position whose "!" the title opens by itself (its own «Information»)
  ROW_STATE = VRFW.commands.VRFW_MM_STATE,   -- () -> ..., "Mods" position (5th), "Save" position (10th), own lower buttons (14th), the game's that left it (15th)
  -- the slide animations of the layout, by lower position, while the row is longer than the game's (each one moves the button after it)
  LOWER_SLIDES = {VRFW.ids.crc32("offset11"), VRFW.ids.crc32("offset12"), VRFW.ids.crc32("offset13")},
  NAME = 3180406576,
  MENU = 3874253475,        -- title_menu_2
  CURSOR = 24113234,        -- cmn05_01_coursor
  COUNT = VRFW.commands.VRFW_MENU_ENTRY_COUNT,       -- CMND_VRFW_MENU_ENTRY_COUNT (host)
  ENTRY = VRFW.commands.VRFW_MENU_ENTRY,       -- CMND_VRFW_MENU_ENTRY (host, i)
  HIDDEN = VRFW.ids.crc32("CMND_VRFW_MENU_HIDDEN_LIST"),
  TEXT_KEY = VRFW.commands.VRFW_TEXT_GET,     -- CMND_VRFW_TEXT_GET (key)
  TEXT_ID = VRFW.commands.TEXT_GET,     -- CMND_TEXT_GET (id)
  SET_TEXT = VRFW.commands.SET_MENU_TEXT_STRING,    -- CMND_SET_MENU_TEXT_STRING (layer, node, text, index)
  EXPLAIN = 499981750,      -- _text_explain01 of the flavour balloon
  SOUND = VRFW.commands.SND_PLAY_SE,
  BUZZER = 2086672038,      -- sy0003
  -- the walkable scene's entry command: told with on_title = 1 that this main menu can ask its own title for the scene
  WALK_COMMAND = "CMND_VRFW_MENU_SCENE_WALK",
  SCENE_GET = VRFW.commands.VRFW_MENU_SCENE,   -- CMND_VRFW_MENU_SCENE (key) -> the scene as declared
  WALK_BACK_FADE = 0.3,     -- the main menu's fade back in when its walk on is refused (seconds, scaled by PC pacing)
  OPEN_FADE = 0.3,          -- the fades round a screen opened with `faded` (seconds)
  MENU_HIDE = VRFW.commands.MENU_HIDE, MENU_SHOW = VRFW.commands.MENU_SHOW,
  DECIDE = 766561556,       -- sy0080
  OPEN_MENU = VRFW.commands.OPEN_MENU_OBJECT,    -- CMND_OPEN_MENU_OBJECT
  IS_MENU = VRFW.commands.IS_EXIST_MENU_OBJECT,     -- CMND_IS_EXIST_MENU_OBJECT (funcLuaMenuCommand)
  CHILD = 2039986631,
  INPUT = 1558704558,       -- menu input on / off
  VISIBLE = VRFW.commands.SET_LAYER_VISIBLE,      -- CMND_SET_LAYER_VISIBLE
  MSG = 2289627655, MSG_BUSY = 898725220, MSG_DONE = 682363669,   -- the system message window
  FADE = VRFW.commands.FADE, FADE_DONE = 2259183189,   -- (on, seconds) the screen fade to black; it is done
  FOCUS_KEY = VRFW.ids.crc32("vrfw_title_row_focus"),
  -- a `top_menu` button: title_main opens the menu as its top menu (title_main/150_menu_scene.lua MT_TopMenu)
  TOP_MENU = "vrfw_title_top_menu",                       -- param (set_u32): the menu's crc32
  TOP_OPEN = VRFW.name_ids.vrfw_menu_scene_root_open,     -- param: title_main leaves its input loop and opens it
  TOP_REQUEST = "VRFW.menu_scene.title_request",          -- menu event: title_main reads its requests again
  TOP_WAIT = 300,           -- frames this menu waits for title_main to close it before it takes the button back
  LABEL_SUFFIX = "Label",   -- a button's short label text key = its text key + this (fits the bar on one line)
  -- the players mark after a label (retail gaiji texts: "1", "1-2", "1-3" players)
  GAIJI = {[1] = 3337686268, [2] = 3561086357, [3] = 433723010},
  LIST_NUM = VRFW.commands.FOCUS_COUNT,-- (layer, n): the focusable instances of a layer
  FOCUS_SET = VRFW.commands.SET_FOCUS,   -- (layer, idx, on): the control focus on / off an instance
  FOCUS_GET = VRFW.commands.FOCUS_INDEX,   -- (layer) -> the instance the control focus is on.
  CTRL = VRFW.commands.SET_ENABLE_CTRL_FOCUS,        -- CMND_SET_ENABLE_CTRL_FOCUS (layer, on)
  ZONE = VRFW.commands.SET_MENU_COLLISION_HIT_ALL,         -- (layer, idx, on): an instance's pointer zone
  BACK = 1522007426,        -- the retail back sound of the title
  IDX0 = 64,
  LOWER_IDX0 = 96,          -- the first list index of the lower row's own buttons
  EMPTY = 63,               -- List index of an instance the row has no button for.
  ID = "menu_engine.title_row",
  -- An upper button's plate, from the retail files (v7.3.1): title00_05 hangs the buttons on _atc_btn01..08 at scale
  -- 0.8; in title00_07 the plate quad _btn_base01_off (texture btn_base01_off, 392 x 160) stands at (-146, 80) from the
  -- button's origin (x right, y up). Its shape (alpha >= 128) fills texture rows 1..157 (edges y 1 and 158); each row is
  -- 324 px wide, and its left edge runs from x 64.9 (top) to 1.8 (bottom): a least-squares fit, 0.4018 px per row.
  PLATE = {scale = 0.8, x = -146, y = 80, top = 1, bottom = 158, left_top = 64.9, left_bottom = 1.8, row = 324},
  T = "title_menu_2",
}

local row_state = {
  ready = false,
  row = nil,
  lower = nil,              -- the lower row while it has own buttons (false = it has none)
  lower_setup = false,      -- a lower button is being laid out
  raw = false,
  co = nil,                 -- the open_menu wait / the locked message
  press = nil,
  restore = nil,
  view = nil,               -- the open group: {key, lo, hi, from} (nil = the row itself)
  focus = nil,
  zone_off = {},
  logged = {},
}

local TR_Log = VRFW.logger.new("title_row")

local function TR_Once(k, ...)
  if not row_state.logged[k] then
    row_state.logged[k] = true
    TR_Log(...)
  end
end

-- a title item: a number as written, or crc32 of the name
local function TR_Id(s)
  if type(s) == "number" then
    return s
  end
  if type(s) ~= "string" or s == "" then
    return 0
  end
  return tonumber(s) or VRFW.ids.crc32(s)
end

-- a menu_text row (id = crc32 of the key) first, then the text engine's key (a mod's text.toml); `optional` = a key a
-- mod may not ship (a button's short label): a missing one answers "" and the text engine logs no warning
local function TR_Text(key, optional)
  if type(key) ~= "string" or key == "" then
    return ""
  end
  local s = VRFW.host.command(TR.TEXT_ID, VRFW.ids.crc32(key))
  if type(s) ~= "string" or s == "" then
    if optional then
      s = VRFW.host.command(TR.TEXT_KEY, key, "", 1)
    else
      s = VRFW.host.command(TR.TEXT_KEY, key)
    end
  end
  return type(s) == "string" and s or ""
end

-- the declared buttons of `host`, in the menu engine's order, with list indices from `idx0`
local function TR_Entries(host, idx0)
  local out = {}
  local n = VRFW.host.command(TR.COUNT, host)
  if type(n) ~= "number" then
    return out
  end
  for i = 1, n do
    local r = table.pack(VRFW.host.command(TR.ENTRY, host, i))
    if type(r[1]) == "string" then
      local e = {key = r[1], text = r[2], kind = r[4], value = tostring(r[5] or ""), path = r[9], order = tonumber(r[12]) or 1000,
                 flavor = r[15], players = tonumber(r[16]) or 1, locked_fn = r[18], locked_text = r[19], gate = r[20],
                 locked_state = r[25] == true,
                 group = type(r[10]) == "string" and r[10] or ""}
      local spr = tostring(r[3] or ""):match("([^:]+)$")
      e.plate = {(r[13] and r[13] ~= "") and VRFW.ids.crc32(r[13]) or 0, (r[14] and r[14] ~= "") and VRFW.ids.crc32(r[14]) or 0,
                 spr and VRFW.ids.crc32(spr) or 0}
      e.item = (type(r[17]) == "string" and r[17] ~= "") and TR_Id(r[17]) or VRFW.ids.crc32(e.key)
      e.as = e.kind == "title" and TR_Id(e.value) or nil
      e.idx = idx0 + #out
      if e.plate[1] == 0 then
        TR_Once("plate " .. e.key, "button " .. e.key .. " has no [entry.title] plate: its instance keeps the art it had")
      end
      out[#out + 1] = e
    end
  end
  return out
end

-- the game's buttons of `host` (nil = the upper row) the mods take out: their title items
local function TR_Hidden(host)
  local set, any = {}, false
  local s = VRFW.host.command(TR.HIDDEN, host or TR.HOST)
  if type(s) == "string" then
    for k in string.gmatch(s, "[^,]+") do
      if not string.find(k, ".", 1, true) then
        set[TR_Id(k)] = true
        any = true
      end
    end
  end
  return set, any
end

-- The function `name` names: a global or a dotted path (VRFW.showroom.top_gate); nil when there is none.
local function TR_Function(name)
  local f = _G
  for part in name:gmatch("[^.]+") do
    f = type(f) == "table" and f[part] or nil
  end
  return type(f) == "function" and f or nil
end

local function TR_Locked(e)
  if e.locked_state then
    return true
  end
  if e.kind == "mode" and type(VRFW.mode) == "table" then
    if not VRFW.mode.on(e.value) or not VRFW.mode.unlocked(e.value) then
      return true
    end
  end
  if type(e.locked_fn) == "string" and e.locked_fn ~= "" then
    local f = TR_Function(e.locked_fn)
    if f == nil then
      TR_Once("lockfn " .. e.key, "button " .. e.key .. ": locked function " .. e.locked_fn .. " is not defined (taken as unlocked)")
      return false
    end
    local ok, r = pcall(f, e.key)
    if not ok then
      TR_Once("lockerr " .. e.key, "button " .. e.key .. ": " .. e.locked_fn .. " failed: " .. tostring(r))
      return false
    end
    return r == true
  end
  return false
end

local function TR_Build()
  row_state.row = false
  local all = TR_Entries(TR.HOST, TR.IDX0)
  -- the groups' members leave the row (they show in the group's sub-row); a group without members is left out
  local members, entries = {}, {}
  for _, e in ipairs(all) do
    if e.group ~= "" then
      members[e.group] = members[e.group] or {}
      table.insert(members[e.group], e)
    end
  end
  for _, e in ipairs(all) do
    if e.group == "" and (e.kind ~= "group" or members[e.value] ~= nil) then
      entries[#entries + 1] = e
    elseif e.kind == "group" then
      TR_Once("empty " .. e.key, "group " .. e.key .. " has no member: left out of the row")
    end
  end
  local hidden, any_hidden = TR_Hidden()
  if #entries == 0 and not any_hidden then
    return
  end
  local rt3, rt8 = VRFW.host.local_value(TR.T, "t3"), VRFW.host.local_value(TR.T, "t8")
  local place = {}
  if type(rt3) == "table" then
    for p, idx in ipairs(rt3) do
      place[idx] = place[idx] or p
    end
  end
  if any_hidden and type(rt8) ~= "table" then
    TR_Once("nohide", "the retail title items are not readable (VRFW.debug off?): [[hide]] of the game's buttons not applied")
  end
  local get_idx = VRFW.host.original(TR.T, "GetItemListIdx")
  local base, gone, last = {}, {}, 0
  local blen = 0
  for i = 0, 31 do
    local ok, idx = pcall(get_idx, i, true)
    if not ok or type(idx) ~= "number" then
      break
    end
    blen = i + 1
    local id = type(rt8) == "table" and rt8[idx] or nil
    if id ~= nil and hidden[id] then
      gone[idx] = true
    else
      local o = place[idx] and place[idx] * 100 or (type(rt3) == "table" and last + 1 or (i + 1) * 100)
      last = o
      base[#base + 1] = {pos = i, idx = idx, order = o}
    end
  end
  local row, j = {}, 1
  for _, b in ipairs(base) do
    while j <= #entries and entries[j].order < b.order do
      row[#row + 1] = {e = entries[j]}
      j = j + 1
    end
    row[#row + 1] = b
  end
  for k = j, #entries do
    row[#row + 1] = {e = entries[k]}
  end
  local n = type(GetItemButtonNum) == "function" and GetItemButtonNum(true) or #row
  if type(n) ~= "number" then
    n = #row
  end
  if #row ~= n then
    TR_Log("WARN the row has " .. #row .. " buttons and the title " .. n .. " upper instances (the served row was not fitted): " ..
      (#row > n and "the last declared buttons are left out" or "the last instances stay empty"))
    while #row > n do
      local cut = nil
      for k = #row, 1, -1 do
        if row[k].e ~= nil then cut = k break end
      end
      table.remove(row, cut or #row)
    end
    while #row < n do
      row[#row + 1] = {empty = true}
    end
  end
  local by_idx, by_item, names = {}, {}, {}
  for p, s in ipairs(row) do
    s.at = p - 1
    if s.e ~= nil then
      by_idx[s.e.idx] = s.at
      by_item[s.e.item] = s.e
      s.e.at = s.at
      s.e.lock = TR_Locked(s.e)
      names[#names + 1] = s.e.key .. "@" .. s.at .. (s.e.lock and "(locked)" or "")
    elseif s.idx ~= nil then
      by_idx[s.idx] = s.at
    end
  end
  for _, list in pairs(members) do
    for _, e in ipairs(list) do
      by_item[e.item] = by_item[e.item] or e
    end
  end
  row_state.row = {slots = row, by_idx = by_idx, by_item = by_item, gone = gone, blen = blen, n = n, members = members,
            main = {slots = row, by_idx = by_idx}}
  TR_Log("row: " .. #row .. " buttons (" .. #base .. " of the game, " .. #entries .. " declared: " .. table.concat(names, ", ") .. ")")
end

local function TR_Row()
  if not row_state.ready or row_state.raw then
    return nil
  end
  if row_state.row == nil then
    local ok, err = pcall(TR_Build)
    if not ok then
      row_state.row = false
      TR_Log("ERROR building the row: " .. tostring(err))
    end
  end
  return row_state.row or nil
end

-- The lower row: the declared buttons first (the served row has room for them, `own`), then the game's without the
-- hidden ones; the moved «Save» and «Mods» after them answer for themselves, so positions from `r.n` on are not in it.
local function TR_BuildLower()
  row_state.lower = false
  local state = table.pack(VRFW.host.command(TR.ROW_STATE))
  local own = tonumber(state[14]) or 0
  if own <= 0 then
    return
  end
  local entries = TR_Entries(TR.LOWER_HOST, TR.LOWER_IDX0)
  local slots, by_idx, by_item, names = {}, {}, {}, {}
  local n = GetItemButtonNum(false)
  if state[1] == 1 then
    n = math.min(n, (tonumber(state[10]) or -1) >= 0 and state[10] or tonumber(state[5]) or n)
  end
  local get_idx, get_item = VRFW.host.original(TR.T, "GetItemListIdx"), VRFW.host.original(TR.T, "GetTitleMenuItemId")
  local hidden = TR_Hidden(TR.LOWER_HOST)
  local gone, pos, out = {}, 0, 0
  for at = 0, n - 1 do
    local e = at < own and entries[at + 1] or nil
    if e ~= nil then
      e.at, e.lock = at, TR_Locked(e)
      slots[at + 1] = {e = e, at = at}
      by_idx[e.idx], by_item[e.item] = at, e
      names[#names + 1] = e.key
    elseif at < own then
      slots[at + 1] = {empty = true, at = at}
    else
      while hidden[get_item(pos, false)] do
        gone[get_idx(pos, false)] = true
        pos, out = pos + 1, out + 1
      end
      local idx = get_idx(pos, false)
      slots[at + 1] = {pos = pos, idx = idx, at = at}
      if idx ~= nil then
        by_idx[idx] = at
      end
      pos = pos + 1
    end
  end
  row_state.lower = {slots = slots, by_idx = by_idx, by_item = by_item, gone = gone, n = n, own = own, grown = own > out}
  TR_Log("lower row: " .. own .. " own buttons before the game's (" .. table.concat(names, ", ") .. "), " .. out .. " hidden")
end

local function TR_LowerRow()
  if not row_state.ready or row_state.raw then
    return nil
  end
  if row_state.lower == nil then
    local ok, err = pcall(TR_BuildLower)
    if not ok then
      row_state.lower = false
      TR_Log("ERROR building the lower row: " .. tostring(err))
    end
  end
  return row_state.lower or nil
end

-- the row on layer `layer` (nil = that layer's buttons are the game's own)
local function TR_RowOf(layer)
  if layer == TR.UPPER then
    return TR_Row()
  elseif layer == TR.LOWER then
    return TR_LowerRow()
  end
  return nil
end

-- true when the game's button of list index `idx` left its row
local function TR_Gone(idx)
  local r, low = TR_Row(), TR_LowerRow()
  return (r and r.gone[idx] or low and low.gone[idx]) == true
end

-- the declared button that stands for title item `id`, in either row
local function TR_ByItem(id)
  local r, low = TR_Row(), TR_LowerRow()
  return r and r.by_item[id] or low and low.by_item[id] or nil
end

-- the row that shows list index `idx`, its layer
local function TR_RowOfIdx(idx)
  for _, layer in ipairs({TR.UPPER, TR.LOWER}) do
    local r = TR_RowOf(layer)
    if r and r.by_idx[idx] ~= nil then
      return r, layer
    end
  end
  return nil
end

-- the slot at position `pos` of the upper or the lower row (nil = not ours: pass on)
local function TR_Slot(pos, upper)
  if type(pos) ~= "number" then
    return nil
  end
  local r = TR_RowOf(upper == true and TR.UPPER or TR.LOWER)
  return r and r.slots[pos + 1] or nil
end

local function TR_Shown(r, p)
  local s = r.slots[p + 1]
  return s ~= nil and not s.empty
end

local function TR_Skip(r, to, from)
  if TR_Shown(r, to) then
    return to
  end
  local step = (type(from) == "number" and to < from) and -1 or 1
  for p = to + step, step > 0 and r.n - 1 or 0, step do
    if TR_Shown(r, p) then
      return p
    end
  end
  if type(from) == "number" and TR_Shown(r, from) then
    return from
  end
  for d = 1, r.n do
    if TR_Shown(r, to - d) then
      return to - d
    elseif TR_Shown(r, to + d) then
      return to + d
    end
  end
  return to
end

-- The shown button of `layer` (its `n` first instances) that stands nearest to instance `at` of `from`, by where they are drawn.
local function TR_Nearest(from, at, layer, n)
  local position = VRFW.commands.LAYER_GLOBAL_POSITION
  local x = VRFW.host.menu_command(position, from, at)
  if type(x) ~= "number" then
    return nil
  end
  local r = TR_RowOf(layer)
  local best, distance
  for p = 0, n - 1 do
    local px = VRFW.host.menu_command(position, layer, p)
    if type(px) == "number" and not (r and r.slots[p + 1] and r.slots[p + 1].empty) and (best == nil or math.abs(px - x) < distance) then
      best, distance = p, math.abs(px - x)
    end
  end
  return best
end

-- the pointer zone of upper instance p: off while it is empty, on again when it shows a button (changes only)
local function TR_Zone(r, p)
  local off = not TR_Shown(r, p)
  if (row_state.zone_off[p] == true) == off then
    return
  end
  row_state.zone_off[p] = off or nil
  VRFW.host.menu_command(TR.ZONE, TR.UPPER, p, not off)
end

-- the label under the row: a button may ship a shorter name as its text key + LABEL_SUFFIX (the game wraps a long label
-- into two lines that leave the bar); else its own text
local function TR_Label(e)
  local s = ""
  if type(e.text) == "string" and e.text ~= "" then
    s = TR_Text(e.text .. TR.LABEL_SUFFIX, true)
  end
  if s == "" then
    s = TR_Text(e.text)
  end
  if s == "" then
    s = e.key
  end
  local g = VRFW.host.command(TR.TEXT_ID, TR.GAIJI[e.players] or TR.GAIJI[1])
  if type(g) == "string" and g ~= "" then
    s = s .. "  " .. g
  end
  return s
end

local function TR_Busy()
  return row_state.co ~= nil
end

local function TR_Restore()
  funcLuaMenuCommand(TR.VISIBLE, TR.CURSOR, 0, true)
  funcLuaMenuCommand(TR.INPUT, TR.MENU, true)
end

local function TR_MessageCo(text)
  funcLuaMenuCommand(TR.INPUT, TR.MENU, false)
  funcLuaMenuCommand(TR.VISIBLE, TR.CURSOR, 0, false)
  coroutine.yield()
  funcLuaCommand(TR.MSG, text, 0, 0, 0, 0, 0, false)
  while funcLuaCommand(TR.MSG_BUSY) do
    coroutine.yield()
  end
  while not funcLuaCommand(TR.MSG_DONE) do
    coroutine.yield()
  end
  TR_Restore()
end

local function TR_OpenCo(menu)
  funcLuaMenuCommand(TR.INPUT, TR.MENU, false)
  funcLuaMenuCommand(TR.VISIBLE, TR.CURSOR, 0, false)
  coroutine.yield()
  funcLuaCommand(TR.OPEN_MENU, menu)
  funcLuaCommand(TR.CHILD, false)
  coroutine.yield()
  while funcLuaMenuCommand(TR.IS_MENU, menu) do
    coroutine.yield()
  end
  funcLuaCommand(TR.CHILD, true)
  TR_Restore()
end

-- A screen that leaves the screen black when it closes (the game's «Información» opens those so): black before it opens,
-- the main menu not drawn behind it, and faded back in once it is gone. Hidden only: a suspended main menu starts over.
local function TR_OpenFadedCo(menu)
  local reset = VRFW.reset
  funcLuaMenuCommand(TR.INPUT, TR.MENU, false)
  funcLuaMenuCommand(TR.VISIBLE, TR.CURSOR, 0, false)
  reset.fade(true, TR.OPEN_FADE)
  reset.wait_fade()
  funcLuaMenuCommand(TR.MENU_HIDE, 1, TR.MENU)
  funcLuaCommand(TR.OPEN_MENU, menu)
  funcLuaCommand(TR.CHILD, false)
  coroutine.yield()
  while funcLuaMenuCommand(TR.IS_MENU, menu) do
    coroutine.yield()
  end
  funcLuaMenuCommand(TR.MENU_SHOW, TR.MENU)
  funcLuaCommand(TR.CHILD, true)
  reset.fade(false, TR.OPEN_FADE)
  reset.wait_fade()
  TR_Restore()
end

-- A command button whose command answered 2, seconds: the main menu fades to black over that long (input off), then
-- the command runs again with faded = 1 (a walkable scene's entry resets the game under its black cover). Refused
-- then, the menu fades back in.
-- A walkable scene's entry answered 3 (CMND_VRFW_MENU_SCENE_WALK with on_title = 1): this main menu goes on itself
-- (VRFW.menu_scene.enter, the menu scene patch of title_menu_2). Over that scene it walks on where the walker stood, as
-- Back does; on the plain main menu it asks its own title for the scene, with no reset, and stays black until the title
-- ends. A menu that cannot go on sends the command again without on_title (the reset); a title that gives the scene up
-- brings the main menu back.
local function TR_WalkCo(e, id, seconds)
  funcLuaMenuCommand(TR.INPUT, TR.MENU, false)
  funcLuaMenuCommand(TR.VISIBLE, TR.CURSOR, 0, false)
  local scene = VRFW.menu_scene
  local how = type(scene) == "table" and type(scene.enter) == "function" and scene.enter(e.key) or nil
  if how == "walk_on" then
    TR_Log("button " .. e.key .. ": the main menu over the scene walks on (no reset)")
    return
  end
  if how == "ask" then
    TR_Log("button " .. e.key .. ": this title asks for the scene (no reset)")
    coroutine.yield()
    while scene.entering() do
      coroutine.yield()
    end
    TR_Log.warn("button " .. e.key .. ": the title gave the scene up: the main menu back")
    VRFW.host.command(VRFW.commands.VRFW_MENU_SCENE_SET, "uncover", "the title row's entry was given up")
    funcLuaCommand(TR.FADE, 0, seconds)
    TR_Restore()
    return
  end
  local r, why = VRFW.host.command(id, e.key, 1)
  if r == 1 then
    TR_Log("button " .. e.key .. ": " .. e.value .. " sent again for the reset (this menu could not go on itself)")
    return
  end
  TR_Log.warn("button " .. e.key .. ": " .. e.value .. " refused (" .. tostring(why) .. ")")
  funcLuaCommand(TR.SOUND, TR.BUZZER)
  funcLuaCommand(TR.FADE, 0, seconds)
  TR_Restore()
end

-- The story a walkable scene's entry plays before the walk (its `entry_story`) while this save slot has steps of it left,
-- or nil. A story started again (debug switch restart_story) also forgets where the walker stood.
local function TR_EntryStory(e)
  local scene = VRFW.host.command(TR.SCENE_GET, e.key)
  local key = type(scene) == "table" and scene.entry_story or nil
  if type(key) ~= "string" or key == "" then return nil end
  local due, restarted = VRFW.story_sequence.entry_due(key)
  if restarted then VRFW.menu_scene_place.forget(e.key) end
  return due and key or nil
end

-- The command of button `e` behind a fade to black; `story` (a walkable scene's entry): that story plays first, over the
-- veiled main menu, and leaves the screen black for the walk.
local function TR_FadeCommandCo(e, id, seconds, walk, story)
  funcLuaMenuCommand(TR.INPUT, TR.MENU, false)
  funcLuaMenuCommand(TR.VISIBLE, TR.CURSOR, 0, false)
  funcLuaCommand(TR.FADE, 1, seconds)
  coroutine.yield()
  while not funcLuaCommand(TR.FADE_DONE) do
    coroutine.yield()
  end
  if story ~= nil then
    TR_Log("button " .. e.key .. ": story " .. story .. " before the walk")
    local how, stopped = VRFW.story_sequence.play(story, {menu = TR.MENU, end_black = true, on_cover = function(on)
      VRFW.menu_veil[on and "hide" or "show"]({TR.MENU})
    end})
    TR_Log("button " .. e.key .. ": story " .. story .. ": " .. how .. " " .. tostring(stopped or ""))
  end
  local r, why = VRFW.host.command(id, e.key, 1, walk and 1 or nil)
  if r == 3 and walk then
    TR_WalkCo(e, id, seconds)
    return
  end
  if r == 1 then
    TR_Log("button " .. e.key .. ": " .. e.value .. " sent after the fade to black")
    return
  end
  TR_Log.warn("button " .. e.key .. ": " .. e.value .. " refused after the fade (" .. tostring(why) .. ")")
  funcLuaCommand(TR.SOUND, TR.BUZZER)
  funcLuaCommand(TR.FADE, 0, seconds)
  TR_Restore()
end

local function TR_RootCo(e, menu)
  funcLuaMenuCommand(TR.INPUT, TR.MENU, false)
  funcLuaMenuCommand(TR.VISIBLE, TR.CURSOR, 0, false)
  -- a root menu a menu scene declares opens over that scene's map with no reset (menu-scene.md «A root menu over the
  -- kept map»): over the scene up, or this title loads the scene for it
  if VRFW.menu_scene ~= nil and VRFW.menu_scene.open_root(e.value) then
    TR_Log("button " .. e.key .. ": root_menu " .. e.value .. ": over the menu scene (no reset)")
    while true do
      coroutine.yield()
    end
  end
  -- otherwise the straight reset, behind a fade to black
  funcLuaCommand(TR.FADE, 1, 0.3)
  coroutine.yield()
  while not funcLuaCommand(TR.FADE_DONE) do
    coroutine.yield()
  end
  VRFW.param.set(TR.FOCUS_KEY, e.item)
  local state = VRFW.host.command(VRFW.commands.VRFW_MENU_SCENE_STATE)
  if state == "up" then
    VRFW.host.command(VRFW.commands.VRFW_MENU_SCENE_SET, "leaving", "title row " .. e.key .. ": root_menu " .. e.value)
  end
  local how = VRFW.reset.straight({ menu = menu, bgm_stop = true, need_carry = true,
    log = function(text) TR_Log("button " .. e.key .. ": root_menu: " .. text) end })
  TR_Log("button " .. e.key .. ": root_menu " .. e.value .. ": " .. how)
  if how == "refused" then
    TR_Log.warn("button " .. e.key .. ": root_menu " .. e.value .. " refused: the game could not be kept for a straight reset")
    VRFW.param.clear(TR.FOCUS_KEY)
    funcLuaCommand(TR.SOUND, TR.BUZZER)
    funcLuaCommand(TR.FADE, 0, 0.3)
    TR_Restore()
    return
  end
  for _ = 1, 900 do
    coroutine.yield()
  end
  TR_Log.warn("button " .. e.key .. ": root_menu: still here 900 frames after the reset")
  funcLuaCommand(TR.FADE, 0, 0.3)
  TR_Restore()
end

-- A `top_menu` button: the main menu fades out and title_main opens the menu in its place (no reset, no carry); when
-- it closes, the title opens this main menu again on this button.
local function TR_TopCo(e, menu)
  funcLuaMenuCommand(TR.INPUT, TR.MENU, false)
  funcLuaMenuCommand(TR.VISIBLE, TR.CURSOR, 0, false)
  funcLuaCommand(TR.FADE, 1, 0.3)
  coroutine.yield()
  while not funcLuaCommand(TR.FADE_DONE) do
    coroutine.yield()
  end
  VRFW.param.replace(TR.FOCUS_KEY, e.item)
  VRFW.param.set_u32(TR.TOP_MENU, menu)
  VRFW.param.replace(TR.TOP_OPEN, 1)
  VRFW.menu_event.emit(TR.TOP_REQUEST)
  TR_Log("button " .. e.key .. ": top_menu " .. e.value .. ": the title opens it in place of the main menu (no reset)")
  for _ = 1, TR.TOP_WAIT do
    coroutine.yield()
  end
  TR_Log.warn("button " .. e.key .. ": top_menu " .. e.value .. ": the title did not open it in " .. TR.TOP_WAIT .. " frames")
  VRFW.param.clear(TR.TOP_OPEN)
  VRFW.param.clear_u32(TR.TOP_MENU)
  VRFW.param.clear(TR.FOCUS_KEY)
  funcLuaCommand(TR.SOUND, TR.BUZZER)
  funcLuaCommand(TR.FADE, 0, 0.3)
  TR_Restore()
end

local function TR_ModeCo(e)
  while type(VRFW.mode) == "table" and VRFW.mode.busy() do
    VRFW.mode.step()
    coroutine.yield()
  end
end

-- the group's sub-row on the row's instances: its members centred, every other instance empty (hidden)
local function TR_GroupView(r, g)
  local list = r.members[g.value] or {}
  local m = math.min(#list, r.n)
  if #list > r.n then
    TR_Once("cut " .. g.key, "group " .. g.key .. " has " .. #list .. " members and the row " .. r.n .. " instances: the last ones are left out")
  end
  local lo = math.floor((r.n - m) / 2)
  local slots, by_idx = {}, {}
  for p = 0, r.n - 1 do
    local e = list[p - lo + 1]
    if p >= lo and p < lo + m and e ~= nil then
      e.at = p
      e.lock = TR_Locked(e)
      slots[p + 1] = {e = e, at = p}
      by_idx[e.idx] = p
    else
      slots[p + 1] = {empty = true, at = p}
    end
  end
  return {slots = slots, by_idx = by_idx, lo = lo, hi = lo + m - 1}
end

-- the row's instances drawn again for `view` (the row's own or a group's), the focus on instance `focus`
local function TR_Show(r, view, focus, open)
  r.slots, r.by_idx = view.slots, view.by_idx
  row_state.view = open
  for p = 0, r.n - 1 do
    funcLuaMenuCommand(TR.VISIBLE, TR.UPPER, p, not r.slots[p + 1].empty)
    TR_Zone(r, p)
    if type(SetupItemButton) == "function" then
      pcall(SetupItemButton, TR.UPPER, p, true)
    end
  end
  funcLuaMenuCommand(TR.LIST_NUM, TR.UPPER, open and (open.hi + 1) or r.n)
  funcLuaMenuCommand(TR.CTRL, TR.UPPER, true)
  local layer, sel = GetSelectItemLayerName(), GetSelectItemIdx()
  if layer ~= nil and sel ~= nil then
    funcLuaMenuCommand(TR.FOCUS_SET, layer, sel, false)
  end
  funcLuaMenuCommand(TR.FOCUS_SET, TR.UPPER, focus, true)
  row_state.focus = focus
  if type(OnChangeFocus) == "function" then
    pcall(OnChangeFocus, TR.UPPER)
  end
  if type(SetupItemName) == "function" then
    for p = 0, r.n - 1 do
      pcall(SetupItemName, p, true)
    end
  end
end

local function TR_SwapCo(open)
  funcLuaMenuCommand(TR.INPUT, TR.MENU, false)
  coroutine.yield()
  local r = TR_Row()
  if r then
    if open ~= nil then
      local v = TR_GroupView(r, open.e)
      open.lo, open.hi = v.lo, v.hi
      TR_Show(r, v, v.lo, open)
      TR_Log("group " .. open.e.key .. " open: members at " .. v.lo .. ".." .. v.hi)
    else
      local from = row_state.view and row_state.view.from or 0
      TR_Show(r, r.main, from, nil)
      TR_Log("group closed: the row again, focus " .. from)
    end
  end
  TR_Restore()
end

local function TR_OpenGroup(e, pos)
  funcLuaCommand(TR.SOUND, TR.DECIDE)
  row_state.co = coroutine.create(function() TR_SwapCo({e = e, from = pos}) end)
  return 1
end

local function TR_CloseGroup()
  funcLuaCommand(TR.SOUND, TR.BACK)
  row_state.co = coroutine.create(function() TR_SwapCo(nil) end)
  return 1
end

local function TR_Refuse(e)
  funcLuaCommand(TR.SOUND, TR.BUZZER)
  TR_Log("button " .. e.key .. " is locked: refused")
  local text = TR_Text(e.locked_text)
  if text ~= "" and row_state.co == nil then
    row_state.co = coroutine.create(function() TR_MessageCo(text) end)
  end
  return 1
end

-- a press of declared button `e` (a1, a2 = OnEnter's; nxt = the title's own OnEnter)
local function TR_Press(e, nxt, a1, a2)
  if e.lock or TR_Locked(e) then
    return TR_Refuse(e)
  end
  if type(e.gate) == "string" and e.gate ~= "" then
    local f = TR_Function(e.gate)
    if f == nil then
      TR_Log.warn("button " .. e.key .. ": gate " .. e.gate .. " is not defined: refused")
      funcLuaCommand(TR.SOUND, TR.BUZZER)
      return 1
    end
    local ok, r = pcall(f, e.key, TR.MENU)   -- the title's menu: the menu the action's screen opens over
    if not ok or r ~= true then
      if not ok then
        TR_Log.warn("button " .. e.key .. ": gate " .. e.gate .. " failed: " .. tostring(r))
      end
      return 1
    end
  end
  TR_Log("button " .. e.key .. " pressed: " .. tostring(e.kind) .. " " .. e.value)
  if e.kind == "open_menu" then
    funcLuaCommand(TR.SOUND, TR.DECIDE)
    local m = VRFW.ids.crc32(e.value)
    row_state.co = coroutine.create(function() TR_OpenCo(m) end)
    return
  elseif e.kind == "root_menu" then
    funcLuaCommand(TR.SOUND, TR.DECIDE)
    local m = VRFW.ids.crc32(e.value)
    row_state.co = coroutine.create(function() TR_RootCo(e, m) end)
    return
  elseif e.kind == "top_menu" then
    funcLuaCommand(TR.SOUND, TR.DECIDE)
    local m = VRFW.ids.crc32(e.value)
    row_state.co = coroutine.create(function() TR_TopCo(e, m) end)
    return
  elseif e.kind == "lua" then
    local f = _G[e.value]
    if type(f) ~= "function" then
      TR_Log("button " .. e.key .. ": function " .. e.value .. " is not defined")
      funcLuaCommand(TR.SOUND, TR.BUZZER)
      return 1
    end
    return f(e.key, a2)
  elseif e.kind == "command" then
    funcLuaCommand(TR.SOUND, TR.DECIDE)
    local id = VRFW.ids.crc32(e.value)
    -- a walkable scene's entry is told that this main menu can ask its own title for the scene (no reset)
    local walk = e.value == TR.WALK_COMMAND
    local story = walk and TR_EntryStory(e) or nil
    if story ~= nil then
      row_state.co = coroutine.create(function() TR_FadeCommandCo(e, id, TR.WALK_BACK_FADE, true, story) end)
      return
    end
    local r, seconds
    if walk then
      r, seconds = VRFW.host.command(id, e.key, 0, 1)
    else
      r, seconds = VRFW.host.command(id, e.key)
    end
    if r == 3 and walk then
      -- the main menu over that scene: it walks on at once, with no fade
      row_state.co = coroutine.create(function() TR_WalkCo(e, id, TR.WALK_BACK_FADE) end)
    elseif r == 2 and tonumber(seconds) then
      -- The command asks for black first (a walkable scene's entry: walk_entry_fade_seconds): the row fades the
      -- main menu out, then sends it again with faded = 1.
      row_state.co = coroutine.create(function() TR_FadeCommandCo(e, id, tonumber(seconds), walk) end)
    end
    return
  elseif e.kind == "title" then
    -- the retail press of that title item, from this position; the title focuses this button when it comes back
    VRFW.param.set(TR.FOCUS_KEY, e.item)
    row_state.press = {pos = a2, id = e.as, upper = a1 == TR.UPPER}
    if type(e.path) == "string" and e.path ~= "" then
      VRFW.page_visit.ask(e.path)      -- the menu opens that page straight away
    end
    local r = table.pack(pcall(nxt, a1, a2))
    row_state.press = nil
    if not r[1] or r[2] == 1 then
      VRFW.param.clear(TR.FOCUS_KEY)
      VRFW.page_visit.ask(nil)
    end
    if not r[1] then
      error(r[2], 0)
    end
    return table.unpack(r, 2, r.n)
  elseif e.kind == "group" then
    return TR_OpenGroup(e, a2)
  elseif e.kind == "mode" then
    if type(VRFW.mode) ~= "table" then
      return TR_Refuse(e)
    end
    local ok, code = VRFW.mode.start(e.value, "title_row", a2, {
      before = function()
        funcLuaMenuCommand(TR.INPUT, TR.MENU, false)
        funcLuaMenuCommand(TR.VISIBLE, TR.CURSOR, 0, false)
      end,
      back = function()
        TR_Restore()
      end,
    })
    if not ok then
      TR_Log("button " .. e.key .. ": mode " .. e.value .. " refused (code " .. tostring(code) .. ")")
      funcLuaCommand(TR.SOUND, TR.BUZZER)
      return 1
    end
    funcLuaCommand(TR.SOUND, TR.DECIDE)
    row_state.co = coroutine.create(function() TR_ModeCo(e) end)
    return
  end
  TR_Log("button " .. e.key .. ": action " .. tostring(e.kind) .. " is not one the title row runs")
  funcLuaCommand(TR.SOUND, TR.BUZZER)
  return 1
end

--- Internal: state of the title row buttons.
VRFW.title_row = VRFW.title_row or {}

-- Internal: true = title item `id` is a declared button whose action runs inside the title (the title is still there after it)
function VRFW.title_row.stays(id)
  local e = TR_ByItem(id)
  return e ~= nil and e.kind ~= "title"
end

--- VRFW.title_row.open_menu(menu[, closed[, faded]]): opens the menu `menu` (its crc32) over the main menu, as a declared button
--- does; `closed()` runs once the player is back. `faded` = true for a screen of the game that ends with the screen
--- black (the advent calendar): behind a fade both ways. Answers false while another button's action runs. Call only from a
--- callback of the main menu.
function VRFW.title_row.open_menu(menu, closed, faded)
  if TR_Busy() then
    return false
  end
  funcLuaCommand(TR.SOUND, TR.DECIDE)
  row_state.co = coroutine.create(function()
    if faded then
      TR_OpenFadedCo(menu)
    else
      TR_OpenCo(menu)
    end
    if closed ~= nil then
      closed()
    end
  end)
  return true
end

--- Internal: title item of the declared button `key`; answers the item, or nil.
function VRFW.title_row.item(key)
  for host, idx0 in pairs({[TR.HOST] = TR.IDX0, [TR.LOWER_HOST] = TR.LOWER_IDX0}) do
    for _, e in ipairs(TR_Entries(host, idx0)) do
      if e.key == key then
        return e.item
      end
    end
  end
  return nil
end

--- Internal: calls fn with the title row wrappers off (fn, ...); answers its results.
function VRFW.title_row.retail(fn, ...)
  local was = row_state.raw
  row_state.raw = true
  local r = table.pack(pcall(fn, ...))
  row_state.raw = was
  if not r[1] then
    error(r[2], 0)
  end
  return table.unpack(r, 2, r.n)
end

-- Internal: the title items of the game's buttons the mods take out of the row (set: item id -> true)
function VRFW.title_row.hidden_items()
  return (TR_Hidden())
end

--- Internal: slot position of the declared title button of the upper row `key`; answers the position, or nil.
function VRFW.title_row.position(key)
  local r = TR_Row()
  if not r then
    return nil
  end
  for _, s in ipairs(r.slots) do
    if s.e ~= nil and s.e.key == key then
      return s.at
    end
  end
  return nil
end

-- The bottom-left corner of upper instance p's plate shape (px of the 1920x1080 screen, y down), or nil.
local function TR_PlateCorner(p)
  local x, y = VRFW.host.menu_command(VRFW.commands.LAYER_GLOBAL_POSITION, TR.UPPER, p)
  if type(x) ~= "number" or type(y) ~= "number" then
    return nil
  end
  local P = TR.PLATE
  return x + (P.left_bottom + P.x) * P.scale, -y + (P.bottom - P.y) * P.scale
end

--- Advanced: Where the declared title button `key` stands on screen: left, top, width, height of the part of its
--- slanted plate a player sees (px of the 1920x1080 screen, y down; the slant included) and the slant (how far right its
--- top edge stands from its bottom edge); nothing while it is not in the row. The plates overlap: each one covers the
--- right part of the one before it, so the seen part ends at the next button's left edge, or at its own right edge
--- when no button follows it. Call only from a callback.
function VRFW.title_row.place(key)
  local at = VRFW.title_row.position(key)
  local r = TR_Row()
  if at == nil or r == nil then
    return nil
  end
  local left, bottom = TR_PlateCorner(at)
  if left == nil then
    return nil
  end
  local P = TR.PLATE
  local row = P.row * P.scale
  if TR_Shown(r, at + 1) then
    local next_left = TR_PlateCorner(at + 1)
    if next_left ~= nil then
      row = math.min(row, next_left - left)
    end
  end
  local height, slant = (P.bottom - P.top) * P.scale, (P.left_top - P.left_bottom) * P.scale
  return left, bottom - height, row + slant, height, slant
end

local function on(point, phase, fn)
  if type(_ENV[point]) == "function" then
    VRFW.host.on(TR.T, point, { id = TR.ID, phase = phase, fn = fn })
  end
end

if VRFW.host ~= nil and type(GetItemListIdx) == "function" and type(OnEnter) == "function" and type(Step) == "function" then
  on("OnInit", "around", function(nxt, ...)
    row_state.ready, row_state.row, row_state.lower, row_state.co = false, nil, nil, nil
    row_state.press, row_state.restore, row_state.view = nil, nil, nil
    row_state.focus, row_state.zone_off = nil, {}
    if VRFW.param.has(TR.FOCUS_KEY) then
      local v = VRFW.param.get(TR.FOCUS_KEY)
      VRFW.param.clear(TR.FOCUS_KEY)
      if type(v) == "number" and v < 0 then
        v = v + 4294967296
      end
      if type(v) == "number" and v ~= 0 then
        row_state.restore = {item = v}
      end
    end
    local r = table.pack(nxt(...))
    row_state.restore = nil
    return table.unpack(r, 1, r.n)
  end)

  -- the instances are known: the row can be laid out (after the online guard's own pass on this point)
  on("SetupItemButtonNum", "after", function()
    row_state.ready, row_state.row, row_state.lower, row_state.view = true, nil, nil, nil
    row_state.focus, row_state.zone_off = nil, {}
  end)

  -- an instance laid out (OnOpenLayer, a group swap): an empty one has no pointer zone, a shown one has it again
  on("SetupItemButton", "around", function(nxt, a1, a2, a3, ...)
    row_state.lower_setup = a1 == TR.LOWER
    local res = table.pack(pcall(nxt, a1, a2, a3, ...))
    row_state.lower_setup = false
    if not res[1] then
      error(res[2], 0)
    end
    if a1 == TR.UPPER and a3 == true and type(a2) == "number" then
      local r = TR_Row()
      if r then
        TR_Zone(r, a2)
      end
    end
    return table.unpack(res, 2, res.n)
  end)

  -- the title opens the "!" of its own «Information» on a fixed lower instance: with own buttons before it, another one
  on("OnSetupLayer", "around", function(nxt, a1, a2, ...)
    if a1 == TR.LOWER and a2 == TR.NEW_POSITION and TR_LowerRow() then
      VRFW.host.menu_command(VRFW.commands.SET_LAYER_ATTACH_LOCATOR_TRACE, a1, a2, TR.NEW_LOCATOR, false)
      return
    end
    return nxt(a1, a2, ...)
  end)

  on("OnChangeFocus", "around", function(nxt, a1, a2, ...)
    local r = a1 == TR.UPPER and TR_Row() or nil
    if r then
      local at = VRFW.host.menu_command(TR.FOCUS_GET, a1)
      if type(at) ~= "number" then
        at = a2
      end
      if type(at) == "number" then
        local to = TR_Skip(r, at, row_state.focus)
        if to ~= at then
          funcLuaMenuCommand(TR.FOCUS_SET, a1, at, false)
          funcLuaMenuCommand(TR.FOCUS_SET, a1, to, true)
          TR_Once("skip " .. at .. ">" .. to, "focus on empty instance " .. at .. ": moved on to " .. to)
          if type(a2) == "number" then
            a2 = to
          end
        end
        row_state.focus = to
      end
    end
    if a2 == nil and select("#", ...) == 0 then
      return nxt(a1)
    end
    return nxt(a1, a2, ...)
  end)

  on("GetItemListIdx", "around", function(nxt, a1, a2)
    -- the title looks for its tournament button in the upper row while it lays out a lower one
    if a2 == true and row_state.lower_setup and not row_state.raw then
      return TR.EMPTY
    end
    local s = TR_Slot(a1, a2)
    if s == nil then
      return nxt(a1, a2)
    elseif s.e ~= nil then
      return s.e.idx
    elseif s.empty then
      return TR.EMPTY
    end
    return nxt(s.pos, a2)
  end)

  on("GetTextureNameItemButton", "around", function(nxt, a1, a2, a3)
    local s = TR_Slot(a1, a3)
    if s ~= nil and s.e ~= nil then
      return s.e.plate[a2] or 0
    elseif s ~= nil and s.empty then
      return 0
    end
    return nxt(a1, a2, a3)
  end)

  on("IsEnableMenuItemButton", "around", function(nxt, a1, a2)
    local s = TR_Slot(a1, a2)
    if s ~= nil and s.e ~= nil then
      return not s.e.lock
    elseif s ~= nil and s.empty then
      return false
    end
    return nxt(a1, a2)
  end)

  on("GetTextNameItemName", "around", function(nxt, a1, a2)
    local s = TR_Slot(a1, a2)
    if s ~= nil and (s.e ~= nil or s.empty) then
      return 0
    end
    return nxt(a1, a2)
  end)

  -- a1 = the label instance (the upper ones, then the lower ones), a2 = upper
  on("GetTextItemName", "around", function(nxt, a1, a2)
    local s = TR_Slot(a2 == true and a1 or a1 - GetItemButtonNum(true), a2)
    if s ~= nil and s.e ~= nil then
      return TR_Label(s.e)
    elseif s ~= nil and s.empty then
      return " "
    end
    return nxt(a1, a2)
  end)

  on("GetPlayableModeGaiji", "around", function(nxt, a1, a2)
    local s = TR_Slot(a1, a2)
    if s ~= nil and s.e ~= nil then
      return TR.GAIJI[s.e.players] or TR.GAIJI[1]
    elseif s ~= nil and s.empty then
      return 0
    end
    return nxt(a1, a2)
  end)

  on("GetTitleMenuItemId", "around", function(nxt, a1, a2)
    if row_state.press ~= nil and (a2 == true) == row_state.press.upper and a1 == row_state.press.pos then
      return row_state.press.id
    end
    local s = TR_Slot(a1, a2)
    local id
    if s ~= nil and s.e ~= nil then
      id = s.e.item
    elseif s ~= nil and s.empty then
      return 0
    else
      id = nxt(a1, a2)
    end
    -- the way back from a "title" press: this button stands for the request it made, the item it pressed does not
    local back = row_state.restore
    if back ~= nil then
      local e = TR_ByItem(back.item)
      if e ~= nil and e.as ~= nil then
        if s ~= nil and s.e == e then
          return e.as
        elseif id == e.as then
          return 0
        end
      end
    end
    return id
  end)

  on("GetLayerNameFromItemListIdx", "around", function(nxt, a1)
    local r, layer = TR_RowOfIdx(a1)
    if r then
      return layer
    end
    if TR_Gone(a1) then
      return 0
    end
    return nxt(a1)
  end)

  on("GetLayerIndexFromItemListIdx", "around", function(nxt, a1)
    local r = TR_RowOfIdx(a1)
    if r then
      return r.by_idx[a1]
    end
    if TR_Gone(a1) then
      return 0
    end
    return nxt(a1)
  end)

  -- the slide animation of a position the title's table does not reach: none
  on("GetOffsetAnimeItemAttachLocator", "around", function(nxt, a1, a2)
    local low = a2 ~= true and TR_LowerRow() or nil
    if low and low.grown and a1 < low.n then
      return TR.LOWER_SLIDES[a1 + 1] or 0
    end
    local v = nxt(a1, a2)
    if v == nil then
      return 0
    end
    return v
  end)

  -- up and down between the rows: the title's fixed links do not know the own lower buttons
  on("GetItemButtonNextFocusIdx", "around", function(nxt, a1, a2)
    local low = TR_LowerRow()
    if low and (a2 ~= true or a1 < low.n) then
      local from, to = TR.UPPER, TR.LOWER
      if a2 == true then
        from, to = to, from
      end
      local at = TR_Nearest(from, a1, to, a2 == true and GetItemButtonNum(true) or low.n)
      if at ~= nil then
        return at
      end
    end
    return nxt(a1, a2)
  end)

  -- the balloon: a declared button's own text; a game button's from its own place in the title's table
  on("SetFlavorBalloonText", "around", function(nxt, ...)
    local layer = GetSelectItemLayerName()
    local r = TR_RowOf(layer)
    if r then
      local sel = GetSelectItemIdx()
      local s = r.slots[(sel or -1) + 1]
      if s ~= nil and s.e ~= nil then
        local text = TR_Text(s.e.flavor)
        if text ~= "" and type(GetCurrentVisibleFlavorLayer) == "function" then
          funcLuaMenuCommand(TR.SET_TEXT, GetCurrentVisibleFlavorLayer(), TR.EXPLAIN, text, 0)
        end
        return
      elseif s ~= nil and s.empty then
        return
      elseif s ~= nil and s.pos ~= sel and type(SetSelectItemLayerInfo) == "function" then
        SetSelectItemLayerInfo(layer, s.pos)
        row_state.raw = true
        local res = table.pack(pcall(nxt, ...))
        row_state.raw = false
        SetSelectItemLayerInfo(layer, sel)
        if not res[1] then
          error(res[2], 0)
        end
        return table.unpack(res, 2, res.n)
      end
    end
    return nxt(...)
  end)

  -- the labels: the title tells upper from lower by the length of its own table; the row's length decides
  on("OnOpenLayer", "after", function(_, a1, a2)
    if a1 ~= TR.NAME or type(a2) ~= "number" then
      return
    end
    local r = TR_Row()
    if r and (a2 < r.blen) ~= (a2 < r.n) and type(SetupItemName) == "function" then
      SetupItemName(a2, a2 < r.n)
    end
  end)

  on("OnEnter", "around", function(nxt, a1, a2)
    if TR_Busy() then
      return 1
    end
    if type(a2) == "number" then
      local r = TR_RowOf(a1)
      if r then
        local s = r.slots[a2 + 1]
        if s ~= nil and s.empty then
          funcLuaCommand(TR.SOUND, TR.BUZZER)
          return 1
        end
        -- by title item: a press another title code forces on any position (top-bar hand-offs) reaches the button too
        local e = r.by_item[GetTitleMenuItemId(a2, a1 == TR.UPPER)]
        if e ~= nil then
          return TR_Press(e, nxt, a1, a2)
        end
      end
    end
    return nxt(a1, a2)
  end)

  on("OnBack", "around", function(nxt, ...)
    if TR_Busy() then
      return 1
    end
    if row_state.view ~= nil then
      return TR_CloseGroup()
    end
    return nxt(...)
  end)

  on("OnFunction", "around", function(nxt, ...)
    if TR_Busy() then
      return
    end
    return nxt(...)
  end)

  -- frame-calls: steps the title row's coroutine only while one runs (row_state.co, made by a row swap or a message); idle
  -- frames call nothing
  on("Step", "after", function()
    if row_state.co ~= nil then
      local ok, err = coroutine.resume(row_state.co)
      if not ok then
        TR_Log("ERROR " .. tostring(err))
        pcall(TR_Restore)
      end
      if not ok or coroutine.status(row_state.co) == "dead" then
        row_state.co = nil
      end
    end
  end)
end
