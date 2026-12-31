-- vrfw: order = 200
-- VRFW's scripts of Items Equipment: `order` keeps the framework's one dispatch order over all its script folders (the former
-- Framework/Scripts name order, docs/internal/scripts.md).

EquipList = EquipList or {}

local info, warn = VRFW.logger("equip_list")

-- The type of the files that declare the disabled rows (their [[add]] records).
local TYPE = "VRFW.Menu.EquipList"
-- [item kind] = 1 while a menu that declares the kind is open: the list builder keeps those items.
local KEPT_KINDS_TABLE = "EquipList.KeptKinds"
-- An item's category is a 16-bit number of the item table.
local LAST_KIND = 0xFFFF
-- Disabled rows logged per session.
local LOGGED_ROWS = 20

local u32 = VRFW.ids.unsigned

-- The declarations by menu name: { [menu] = { [item kind] = reason } }; the stat rules (`stats`) go to EquipList.stat_rules
-- ({ [menu] = { mod, stats, stat_text, reason } }).
local function declared()
  if EquipList.by_menu then return EquipList.by_menu end
  local by_menu, count, stat_rules = {}, 0, {}
  for _, f in ipairs(VRFW.declarations.entries(TYPE)) do
    local d = f.record
    local where = tostring(f.mod) .. ": [[add]] " .. tostring(d.id)
    if type(d.id) ~= "string" or d.id == "" then
      warn(where .. " has no id (left out)")
    elseif type(d.menu) ~= "string" or d.menu == "" then
      warn(where .. " names no menu (left out)")
    elseif type(d.reason) ~= "string" or d.reason == "" then
      warn(where .. " has no reason (left out)")
    elseif type(d.stats) == "string" and d.stats ~= "" then
      if stat_rules[d.menu] ~= nil then
        warn(where .. ": menu " .. d.menu .. " has a stat rule already (left out)")
      elseif type(d.stat_text) ~= "string" or d.stat_text == "" then
        warn(where .. " has no stat_text (left out)")
      else
        stat_rules[d.menu] = { mod = f.mod, stats = d.stats, stat_text = d.stat_text, reason = d.reason }
      end
    elseif type(d.item_kinds) ~= "table" or #d.item_kinds == 0 then
      warn(where .. " names no item kind and no stats (left out)")
    else
      local kinds = by_menu[d.menu] or {}
      for _, kind in ipairs(d.item_kinds) do
        if type(kind) ~= "number" or kind ~= math.floor(kind) or kind < 1 or kind > LAST_KIND then
          warn(where .. ": item kind " .. tostring(kind) .. " is not 1.." .. LAST_KIND .. " (left out)")
        elseif kinds[kind] ~= nil then
          warn(where .. ": item kind " .. tostring(kind) .. " of menu " .. d.menu .. " is already declared (left out)")
        else
          kinds[kind] = d.reason
          count = count + 1
        end
      end
      if next(kinds) ~= nil then by_menu[d.menu] = kinds end
    end
  end
  EquipList.by_menu, EquipList.declared_kinds, EquipList.stat_rules = by_menu, count, stat_rules
  return by_menu
end

-- The list builder drops every item that fails the equip test, as the game does.
local function keep_nothing()
  EquipList.open = nil
  local ok, e = pcall(VRFW.native.table_clear, KEPT_KINDS_TABLE)
  if not ok then warn(KEPT_KINDS_TABLE .. ": " .. tostring(e)) end
end

-- (menu name) -> n: the list builder keeps the n item kinds declared for the menu (0 = none, or the hook is off)
function EquipList.CmdOpen(menu)
  if not EquipList.hook then return 0 end
  keep_nothing()
  local kinds = type(menu) == "string" and declared()[menu] or nil
  if kinds == nil then return 0 end
  local n = 0
  for kind in pairs(kinds) do
    local ok, e = pcall(VRFW.native.table_set, KEPT_KINDS_TABLE, kind, 1)
    if not ok then
      warn(KEPT_KINDS_TABLE .. ": " .. tostring(e) .. ": menu " .. menu .. " lists no disabled row")
      keep_nothing()
      return 0
    end
    n = n + 1
  end
  EquipList.open = kinds
  if not EquipList.open_logged then
    EquipList.open_logged = true
    info(string.format("menu %s open: %d item kind(s) kept in its lists (first time this session)", menu, n))
  end
  return n
end

-- () -> true: the list builder drops every item that fails the equip test again
function EquipList.CmdClose()
  keep_nothing()
  return true
end

-- (character handle, inventory handle) -> disabled, reason: the item is of a kept kind and fails the character's
-- equip test (the game's own test, asked again: the hook changes only the list builder's call of it).
function EquipList.CmdRow(character, inv)
  local kinds = EquipList.open
  if kinds == nil or type(character) ~= "number" or type(inv) ~= "number" or character == 0 or inv == 0 then
    return false
  end
  local okI, item = pcall(VRFW.item.of_inv, u32(inv))
  if not okI or type(item) ~= "number" then return false end
  local okK, kind = pcall(VRFW.call, "Item.Category", u32(item))
  local reason = okK and kinds[kind] or nil
  if reason == nil then return false end
  local okT, fits = pcall(VRFW.call, "Item.CharaCanEquip", u32(character), u32(inv))
  if not okT then
    if not EquipList.test_failed then
      EquipList.test_failed = true
      warn("the equip test did not answer (" .. tostring(fits) .. "): the rows of the kept kinds are drawn disabled")
    end
    return true, reason
  end
  if fits == true then return false end
  EquipList.logged_rows = (EquipList.logged_rows or 0) + 1
  if EquipList.logged_rows <= LOGGED_ROWS then
    info(string.format("disabled row #%d: character 0x%08X fails the equip test of item 0x%08X (kind %d, inventory 0x%08X)",
      EquipList.logged_rows, u32(character), u32(item), kind, u32(inv)))
  end
  return true, reason
end

-- The words of the stats an equipment item changes, in the engine's order.
local STATS = VRFW.match.stat_names()

-- The own stats of player `character` by stat rule `rule` as a list in the order of STATS; nil when the mod does not answer.
local function own_stats(rule, character)
  local ok, stats, why = pcall(VRFW.call_export, rule.mod, rule.stats, character)
  local list = {}
  for i = 1, #STATS do
    list[i] = ok and type(stats) == "table" and tonumber(stats[i - 1]) or nil
    if list[i] == nil then
      if not EquipList.stats_failed then
        EquipList.stats_failed = true
        warn(string.format("%s of %s gives no stats of 0x%08X (%s): no item is refused for them", rule.stats,
          tostring(rule.mod), character, tostring(ok and why or stats)))
      end
      return nil
    end
  end
  return list
end

-- (menu name, character handle) -> reason, the text keys of 7 stats, the 7 stats without the equipment: the menu refuses an item that lowers
-- one of them by more than the player has left; nothing when no mod declares the rule or his stats are not read
function EquipList.CmdStats(menu, character)
  if type(menu) ~= "string" or type(character) ~= "number" or character == 0 then return end
  declared()
  local rule = EquipList.stat_rules[menu]
  local stats = rule ~= nil and own_stats(rule, u32(character)) or nil
  if stats == nil then return end
  local answer = { rule.reason }
  for _, word in ipairs(STATS) do answer[#answer + 1] = VRFW.text_fold.fill_template(rule.stat_text, word) end
  for _, value in ipairs(stats) do answer[#answer + 1] = value end
  return table.unpack(answer)
end

--- The stats without equipment the best equipment pick of player `character` may lower, never below 0 (a list of 7; the
--- first stat rule declared by menu name); nil when no mod declares one or his stats are not read.
function EquipList.StatsHeld(character)
  declared()
  local menus = {}
  for menu in pairs(EquipList.stat_rules) do menus[#menus + 1] = menu end
  table.sort(menus)
  return menus[1] ~= nil and own_stats(EquipList.stat_rules[menus[1]], u32(character)) or nil
end

local function start()
  local by_menu = declared()
  if next(by_menu) == nil then
    info("no mod declares disabled rows of an equipment list: the list builder is not hooked")
    return
  end
  local ok, on, why = pcall(VRFW.hook.apply, "EquipList.CanEquip")
  if not ok or on ~= true then
    VRFW.error("equip_list: the list builder hook is not installed (" .. tostring(ok and why or on) .. "): items that fail the equip test stay out of the lists")
    return
  end
  EquipList.hook = true
  local names = {}
  for menu in pairs(by_menu) do names[#names + 1] = menu end
  table.sort(names)
  info(string.format("%d item kind(s) declared for %s; list builder hooked", EquipList.declared_kinds, table.concat(names, " ")))
end

start()
