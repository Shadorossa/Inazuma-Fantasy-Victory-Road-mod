-- vrfw: order = 940
-- Synergy categories (docs/framework/synergy.md §10): both slots list every synergy, the list keeps the synergies of the category tab the screen selected (grouped by category when none is selected), the icons get their category's plates, and the menus ask the equip rule.
VRFW.synergy_category_commands = VRFW.synergy_category_commands or {}

local Categories = VRFW.synergy_categories
local PickerList = VRFW.picker_list
local Id = VRFW.ids
local u32 = Id.unsigned
local rd = VRFW.memory.read
local info, warn = VRFW.logger("synergy_categories")

-- The synergy slots' kind masks (1 << 40 and 1 << 41), as the high word of the u64.
local SLOT_KINDS_HIGH = 0x300
-- SynergyIconDraw's request: the active overlay's flag; the texture slots it sets.
local REQ_ITEM, REQ_ACTIVE = 4, 0xA
local SLOT_PLATE, SLOT_ACTIVE = VRFW.crc32("synergy_icon_base01"), VRFW.crc32("synergy_active01")

local ON = Categories.rule_on()

-- The synergy screen's category tab: the index of the category its list keeps (nil: no tab, the list is grouped), and
-- how many synergy lists were built for a tab, so the screen knows whether a tab change rebuilt its list.
local selected, tab_builds = nil, 0

-- The kind of the synergy screen's list for the shared missing rows (Features/Docks/Scripts/picker_missing.lua), and
-- whether its album was handed over.
local MISSING_KIND = "synergy"
local album_sent = false

-- Hands every synergy of a category to the missing rows, once: the categories in bar order, each in its synergies'
-- order, without the ones a mod hides (VRFW.item.hidden: nobody can get them). The player's own rows keep the game's sort
-- and the missing ones follow.
local function send_album()
  if album_sent then return end
  album_sent = true
  local hidden = VRFW.item.hidden_set()
  local by_category = {}
  for id, c in pairs(Categories.items()) do
    if not hidden[id] then
      by_category[c.index] = by_category[c.index] or {}
      table.insert(by_category[c.index], id)
    end
  end
  local items = {}
  for i = 1, #Categories.list() do
    local ids = by_category[i] or {}
    table.sort(ids)
    for _, id in ipairs(ids) do items[#items + 1] = id end
  end
  local count, why = VRFW.call_script("PickerMissing.Album", MISSING_KIND, items, true)
  if type(count) ~= "number" then
    warn("album not handed over (" .. tostring(why) .. "): the list shows only the player's synergies")
  end
end

--- CMND_VRFW_SYNERGY_CATEGORIES() -> array of { key, name, description, r, g, b, sheet, plate, plate_active, plate_off, tab_icon, tab_icon_off, count } in list order, and true when the equip rule is on.
function VRFW.synergy_category_commands.list()
  if ON then send_album() end
  local out = {}
  for i, c in ipairs(Categories.list()) do
    out[i] = { key = c.key, name = c.name, description = c.description, r = c.r, g = c.g, b = c.b, sheet = c.sheet,
      plate = c.plate, plate_active = c.plate_active, plate_off = c.plate_off, tab_icon = c.tab_icon,
      tab_icon_off = c.tab_icon_off, count = c.count }
  end
  return out, ON
end

--- CMND_VRFW_SYNERGY_CATEGORY_SELECT(index) -> the selected category's place (0 for none), the count of synergy lists built for a tab so far; index 0 (or one that names no category) lets the lists be grouped again.
function VRFW.synergy_category_commands.select(index)
  index = tonumber(index) or 0
  selected = Categories.list()[index] and index or nil
  return selected or 0, tab_builds
end

--- CMND_VRFW_SYNERGY_CATEGORY(item) -> the category key ("" for none), its place in the list (0 for none).
function VRFW.synergy_category_commands.of(item)
  local c = Categories.of(tonumber(item) or 0)
  if not c then return "", 0 end
  return c.key, c.index
end

--- CMND_VRFW_SYNERGY_EQUIP_CHECK(item1, item2, slot, item) -> "free" | "moves" | "taken", the other slot (0 for none); always "free" while the rule is off.
function VRFW.synergy_category_commands.equip_check(item1, item2, slot, item)
  if not ON then return "free", 0 end
  item = u32(tonumber(item) or 0)
  local c = Categories.of(item)
  local held = Categories.held({ tonumber(item1) or 0, tonumber(item2) or 0 })
  local state, other = VRFW.equip_rules.place(held, tonumber(slot) or 1, item, c and c.key or "")
  return state, other or 0
end

--- CMND_VRFW_SYNERGY_INACTIVE(item1, item2) -> the slot the rule keeps inactive (0 for none).
function VRFW.synergy_category_commands.inactive(item1, item2)
  for slot in pairs(Categories.inactive({ tonumber(item1) or 0, tonumber(item2) or 0 })) do return slot end
  return 0
end

-- A synergy slot's list fill: the mask names both synergy kinds.
local function on_list_fill(ev)
  local mask = ev.args[2]
  if type(mask) ~= "number" or mask < 0 or mask >= 2 ^ 53 then return nil end
  local wide = Id.from_words(bit32.bor(Id.high_word(mask), SLOT_KINDS_HIGH), u32(mask))
  if wide == mask then return nil end
  return { args = { [2] = wide } }
end

-- The rows of the selected category, in the built order; a list without synergies is not the synergy screen's.
local function keep_selected(list, rows)
  local kept, synergy_rows = {}, 0
  for i, item in ipairs(rows.items) do
    local c = Categories.of(item)
    if c then synergy_rows = synergy_rows + 1 end
    if c and c.index == selected then kept[#kept + 1] = i end
  end
  if synergy_rows == 0 then return nil end
  tab_builds = tab_builds + 1
  if #kept == rows.n then return nil end
  local ok, err = PickerList.write(list, rows, kept)
  if not ok then warn("list not kept to category " .. tostring(selected) .. ": " .. err) end
  return nil
end

-- A built synergy list: the selected category's rows; without a selected category the rows grouped by category in list
-- order (the built order kept inside a category, rows of no category last).
local function on_built(ev)
  local list = ev.args[1]
  -- before the category is kept, so an empty category still has the player's other rows to copy
  if selected then
    local members = {}
    for id, c in pairs(Categories.items()) do
      if c.index == selected then members[id] = true end
    end
    VRFW.call_script("PickerMissing.apply", MISSING_KIND, list, ev.args[2], members)
  end
  local rows, why = PickerList.read(list)
  if not rows then
    if why then VRFW.debug("synergy_categories: list left as built: " .. why) end
    return nil
  end
  if selected then return keep_selected(list, rows) end
  local rank, any = {}, false
  for i, item in ipairs(rows.items) do
    local c = Categories.of(item)
    if c then any = true end
    rank[i] = c and c.index or math.huge
  end
  if not any then return nil end
  local order = {}
  for i = 1, rows.n do order[i] = i end
  table.sort(order, function(a, b)
    if rank[a] ~= rank[b] then return rank[a] < rank[b] end
    return a < b
  end)
  local moved = false
  for i, from in ipairs(order) do
    if from ~= i then moved = true break end
  end
  if not moved then return nil end
  local ok, err = PickerList.write(list, rows, order)
  if not ok then warn("list not grouped: " .. err) end
  return nil
end

-- A categorized synergy's icon: its category's plate over the flag / tower frame, and its active overlay.
local function on_icon(ev)
  local layer, request = ev.args[1], ev.args[2]
  if not VRFW.memory.is_pointer(request) then return nil end
  local c = Categories.of(rd("u32", request + REQ_ITEM) or 0)
  if not c then return nil end
  pcall(VRFW.call, "SynergyCategories.SetLayerSprite", layer, c.sheet, c.plate, SLOT_PLATE, 0, 1)
  if (rd("u8", request + REQ_ACTIVE) or 0) == 1 then
    pcall(VRFW.call, "SynergyCategories.SetLayerSprite", layer, c.sheet, c.plate_active, SLOT_ACTIVE, 0, 1)
  end
  return nil
end

-- The player card's synergy marks: its two texture slots, the request's offsets and the teams' synergy slots.
local CARD_SLOTS = {}
for i, name in ipairs({ "icon_synergy01", "icon_synergy02" }) do CARD_SLOTS[i] = u32(Id.parse(name, { hash_names = true })) end
local Memory = VRFW.memory
-- A profile number (a struct field's offset, a struct's size, a field), nil when the profile lacks it.
local function known(read, ...)
  local ok, v = pcall(read, ...)
  return ok and type(v) == "number" and v or nil
end
local CARD = {}
for _, f in ipairs({ "Chara", "TeamSet", "TeamType", "ByTeamNo", "TeamNo" }) do CARD[f] = known(Memory.field_of, "SynergyCardRequest", f) end
local TEAM_SLOTS = known(Memory.field_of, "TeamInfo", "Synergies")
local MATCH_SLOTS = known(Memory.field_of, "MatchTeam", "Synergies")
local SLOT_SIZE = known(Memory.size_of, "TeamSynergySlot")
local MATCH_RECORDS = known(VRFW.game.field, "Match.TeamRecords")
local MATCH_STRIDE = known(VRFW.game.field, "Match.TeamStride")
local MATCH_TEAMS = known(VRFW.game.field, "Match.TeamCount")
-- The card marks run only when the profile gives every number they read.
local CARD_READY = CARD.Chara and CARD.TeamSet and CARD.TeamType and CARD.ByTeamNo and CARD.TeamNo and TEAM_SLOTS
  and MATCH_SLOTS and SLOT_SIZE and MATCH_RECORDS and MATCH_STRIDE and MATCH_TEAMS and true or false
local item_buffer = nil

-- The address of the first synergy slot of the card's team, or nil.
local function card_team_slots(request)
  if (rd("u8", request + CARD.ByTeamNo) or 0) == 1 then
    local no, block = rd("u8", request + CARD.TeamNo) or MATCH_TEAMS, VRFW.game["SynergyCategories.MatchBlock"]()
    if no >= MATCH_TEAMS or not block then return nil end
    return block + MATCH_RECORDS + no * MATCH_STRIDE + MATCH_SLOTS
  end
  local party = VRFW.game["SynergyCategories.Party"]()
  if not party then return nil end
  local ok, team = pcall(VRFW.call, "Team.SetStruct", party, rd("u8", request + CARD.TeamSet) or 0,
    rd("u8", request + CARD.TeamType) or 0)
  if not ok or not Memory.is_pointer(team) then return nil end
  return team + TEAM_SLOTS
end

-- Whether the card's player is a member of synergy `item` on the card's team.
local function card_member(request, item)
  item_buffer = item_buffer or Memory.buffer("synergy_card_item", 4)
  Memory.write("u32", item_buffer, item)
  local chara = rd("u32", request + CARD.Chara) or 0
  local ok, member
  if (rd("u8", request + CARD.ByTeamNo) or 0) == 1 then
    ok, member = pcall(VRFW.call, "SynergyCategories.MemberMatch", chara, item_buffer, rd("u8", request + CARD.TeamNo) or 0)
  else
    ok, member = pcall(VRFW.call, "SynergyCategories.Member", chara, item_buffer, rd("u8", request + CARD.TeamSet) or 0,
      rd("u8", request + CARD.TeamType) or 0)
  end
  return ok and member == 1
end

-- A drawn player card: each synergy mark takes the plate of its synergy's category, in the game's order (the first
-- mark stands for the first synergy he is in, the second for the second slot's when he is in both).
local function on_card_icon(ev)
  local layer, request = ev.args[1], ev.args[2]
  if not Memory.is_pointer(request) then return nil end
  local slots = card_team_slots(request)
  if not slots then return nil end
  local mark = 0
  for i = 1, #CARD_SLOTS do
    local item = rd("u32", slots + (i - 1) * SLOT_SIZE) or 0
    if item ~= 0 and card_member(request, item) then
      mark = mark + 1
      local c = Categories.of(item)
      if c then pcall(VRFW.call, "SynergyCategories.SetLayerSprite", layer, c.sheet, c.plate, CARD_SLOTS[mark], 0, 1) end
    end
  end
  return nil
end

VRFW.on("hook:SynergyCategories.ListFill", on_list_fill)
VRFW.on("hook:VRFW.EquipPickerListBuilt:post", function(ev)
  if not ON then return nil end
  return on_built(ev)
end)
VRFW.on("hook:SynergyCategories.Icon:post", on_icon)
VRFW.on("hook:SynergyCategories.CardIcon:post", on_card_icon)

if ON then
  local applied = {}
  local hooks = { "SynergyCategories.ListFill", "SynergyCategories.Icon" }
  if CARD_READY then hooks[#hooks + 1] = "SynergyCategories.CardIcon"
  else warn("card synergy marks left as the game draws them: the profile lacks an offset of SynergyCardRequest, TeamInfo, MatchTeam or TeamSynergySlot") end
  for _, name in ipairs(hooks) do
    local ok, r, why = pcall(VRFW.hook.apply, name)
    applied[#applied + 1] = name .. ((ok and r) and " on" or (" OFF (" .. tostring(ok and why or r) .. ")"))
  end
  local n = 0
  for id in pairs(Categories.items()) do
    pcall(VRFW.native.table_set, "SynergyCategories.Items", id, 1)
    n = n + 1
  end
  info(string.format("%d categories, %d synergies; %s", #Categories.list(), n, table.concat(applied, ", ")))
end
