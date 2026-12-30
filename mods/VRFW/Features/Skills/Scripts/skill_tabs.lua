-- vrfw: order = 870

SkillTabs = SkillTabs or {}

local D = VRFW.declarations
local Id = VRFW.ids

local info, warn = VRFW.logger("skill_tabs")

local TAB_ON = false      -- the native list is the registry's
local GAME = nil          -- the game's tabs (categories in table order), read on demand
local LIST = {}           -- the native list's categories (TAB_ON)
local HAS = {}            -- category -> true (TAB_ON)
local GROUPS = {}         -- group name -> { start, count }
local GROUP_ORDER = {}
local INFO = {}
local WIN = { 0, 0 }      -- the window in force: start, count
local WINDOW_CELL = nil   -- the data cell the table stub reads the window from (`start << 8 | count`)
local OWN_KINDS = {}      -- the own row kinds written: { bit, category } (the locked rows' catalogue)
local CATALOG = nil       -- the locked rows' item catalogue text, read once
local STAGE_ITEMS = nil   -- the evolution stages' manual items text, read with CATALOG

local rd = VRFW.memory.read

local function apply(name, arg)
  local ok, r = pcall(VRFW.patch.apply, name, arg)
  if not ok then
    warn(name .. ": " .. tostring(r))
    return false
  end
  return r == true
end

local function game_tabs()
  if GAME then return GAME end
  local ok1, lea = pcall(VRFW.game.symbol, "Technique.SkillTabsTable")
  local ok2, cnt = pcall(VRFW.game.symbol, "Technique.SkillTabsCount")
  if not (ok1 and ok2 and lea and cnt) then return nil, "the tab sites are not on this build" end
  local b0, b1, b2 = rd("u8", lea), rd("u8", lea + 1), rd("u8", lea + 2)
  if not (b0 == 0x48 and b1 == 0x8D and b2 == 0x3D) then
    return nil, "the tab table's `lea` is not the game's (another mod changed it)"
  end
  local disp = rd("i32", lea + 3)
  local n = rd("u32", cnt)
  if not disp or not n or n == 0 or n > 255 then return nil, "the tab count is not readable" end
  local at = lea + 7 + disp
  local t = {}
  for i = 0, n - 1 do
    local c = rd("u8", at + i)
    if not c then return nil, "the tab table is not readable" end
    t[#t + 1] = c
  end
  GAME = t
  return t
end

local function load_decls()
  local schema, why = D.schema("VRFW.Menu.SkillTab")
  if not schema then
    warn(why .. ": the skill tab service stays off")
    return nil
  end
  local decls, skipped = D.load(schema, warn)
  local tabs, hides = {}, {}
  for _, d in ipairs(decls) do
    if d.entry == "SkillTab" then tabs[#tabs + 1] = d else hides[#hides + 1] = d end
  end
  return { schema = schema, tabs = tabs, hides = hides, skipped = skipped }
end

-- the keys a declaration may change on a tab (merged per category, later mod wins key by key)
local TAB_KEYS = { order = true, group = true, groups = true, hidden = true, icon = true, icon_atlas = true, icon_sprite = true,
  icon_sprite_off = true, icon_image = true, text = true, filter = true, filter_group = true, list_icon = true }

-- the crc32 of tab `t`'s list row icon sprite (`list_icon`), 0 when it names none
local function list_icon_of(t)
  if type(t.list_icon) ~= "string" or t.list_icon == "" then return 0 end
  return Id.unsigned(VRFW.crc32(t.list_icon))
end

local function id_or_zero(v)
  if v == nil then return 0 end
  return D.id_of(v) or 0
end

-- the atlas, lit sprite and unfocused sprite ids of tab `t`: its icon_image (and that icon's `<name>_off`), else its
-- icon_atlas / icon_sprite / icon_sprite_off
local function tab_sprites(t)
  if t.icon_image == nil then
    return id_or_zero(t.icon_atlas), id_or_zero(t.icon_sprite), id_or_zero(t.icon_sprite_off or t.icon_sprite)
  end
  local lit = VRFW.icons.resolve(t.icon_image)
  if lit == nil then
    warn(string.format("tab %d (%s): icon_image %q is no declared [[VRFW.Icon]]: the plate's own icon", t.category,
      tostring(t.from), t.icon_image))
    return 0, 0, 0
  end
  local off = VRFW.icons.resolve(t.icon_image .. "_off")
  if off ~= nil and off.atlas_id ~= lit.atlas_id then
    warn(string.format("tab %d: %s_off is on another atlas than %s: the lit icon on both", t.category, t.icon_image,
      t.icon_image))
    off = nil
  end
  return lit.atlas_id, lit.picture_id, (off or lit).picture_id
end

-- the title's text: a key of the text engine (in the game's language), or "" (an id: the game's own lookup)
local function text_of(v)
  if type(v) ~= "string" or Id.parse(v) then return "" end
  local ok, s = pcall(VRFW.text, v)
  if ok and type(s) == "string" then return s end
  return ""
end

local function build_list(game, tabs)
  local by_cat, seq = {}, {}
  for i, c in ipairs(game) do
    if not by_cat[c] then
      by_cat[c] = { category = c, order = 10 * i, base = i, game = true }
      seq[#seq + 1] = by_cat[c]
    end
  end
  local last = 10 * #game
  for k, d in ipairs(tabs) do
    local c = d.v.category
    local t = by_cat[c]
    if not t then
      last = last + 10
      t = { category = c, order = last, base = #game + k, game = false }
      by_cat[c] = t
      seq[#seq + 1] = t
    end
    for key in pairs(d.given) do
      if TAB_KEYS[key] then t[key] = d.v[key] end
    end
    t.from = d.where
  end
  local list = {}
  for _, t in ipairs(seq) do
    if not t.hidden then list[#list + 1] = t end
  end
  table.sort(list, function(a, b)
    if a.order ~= b.order then return a.order < b.order end
    return a.base < b.base
  end)
  return list
end

-- True when `category` is in one of `ranges` (inclusive { first, last } pairs).
local function in_ranges(category, ranges)
  for _, r in ipairs(ranges) do
    if type(r) == "table" and category >= r[1] and category <= r[2] then return true end
  end
  return false
end

-- The test of the categories the game's list view makes a tab of (the schema's [add.list_view]), or nil, why.
local function list_view_builds(schema)
  local lv = schema.list_view
  if type(lv) ~= "table" or type(lv.categories) ~= "table" or type(lv.ranges) ~= "table" then
    return nil, schema.where .. ": [add.list_view] categories / ranges missing"
  end
  local one = {}
  for _, c in ipairs(lv.categories) do one[c] = true end
  return function(category)
    return one[category] == true or in_ranges(category, lv.ranges)
  end
end

local function tab_name(t)
  return string.format("%d (%s)", t.category, tostring(t.from or "game"))
end

-- The tabs of `list` the list view builds no tab of, each with the next of `free_bits` as its own row kind
-- ({ tab, category, bit, mask }, list order). A tab past the last bit leaves `list` (WARN).
local function own_row_kinds(list, builds, free_bits)
  local own, left = {}, {}
  local bits = type(free_bits) == "table" and free_bits or {}
  for i = 1, #list do
    local t = list[i]
    if not builds(t.category) then
      local bit = bits[#own + 1]
      if bit ~= nil then
        own[#own + 1] = { tab = t, category = t.category, bit = bit, mask = 2 ^ bit }
      else
        left[#left + 1] = t
      end
    end
  end
  if #left > 0 then
    local names = {}
    for _, t in ipairs(left) do names[#names + 1] = tab_name(t) end
    for i = #list, 1, -1 do
      for _, t in ipairs(left) do
        if list[i] == t then table.remove(list, i) break end
      end
    end
    warn(string.format("the list view builds no tab of category %s and the %d free row kinds are taken: left out of the "
      .. "tab bar", table.concat(names, ", "), #bits))
  end
  return own
end

-- The stub request of `code` (a schema [add.code.<name>]: head = { length, refs }, unit = { bytes, refs, imm }, tail =
-- { bytes, refs }): the declared head, `unit` once per record of `values` (an imm's `value` names a record field), the
-- tail. Refs and imm are code-relative, as VRFW.patch.apply takes them.
local function stub_request(code, values)
  local append, refs, imm = {}, {}, {}
  local function place(part, at)
    for _, r in ipairs(part.refs or {}) do
      refs[#refs + 1] = { at = at + r.at, to = r.to, branch = r.branch }
    end
  end
  local function add(part, record)
    local at = code.head.length + #append
    for b in tostring(part.bytes):gmatch("%S+") do append[#append + 1] = b end
    place(part, at)
    for _, x in ipairs(part.imm or {}) do
      imm[#imm + 1] = { at = at + x.at, width = x.width, value = record[x.value] }
    end
  end
  place(code.head, 0)
  for _, v in ipairs(values) do add(code.unit, v) end
  add(code.tail, {})
  return { append = table.concat(append, " "), refs = refs, imm = imm }
end

-- Writes the own row kinds of the tabs of `own` still in `list`: the tab setup's stub first (without it the tab is left
-- out: the list view would skip it), then the rows' stub (without it the tab stays, empty).
local function write_row_kinds(schema, list, own)
  local shown, kept = {}, {}
  for _, t in ipairs(list) do shown[t] = true end
  for _, k in ipairs(own) do
    if shown[k.tab] then kept[#kept + 1] = k end
  end
  if #kept == 0 then return end
  local code = schema.code or {}
  local names = {}
  for _, k in ipairs(kept) do names[#names + 1] = string.format("%s bit %d", tab_name(k.tab), k.bit) end
  if type(code.tab_kind) ~= "table" or type(code.row_kind) ~= "table" then
    warn(schema.where .. ": [add.code.tab_kind] / [add.code.row_kind] missing: left out " .. table.concat(names, ", "))
  elseif not apply("SkillTabs.TabKind", stub_request(code.tab_kind, kept)) then
    VRFW.error("skill_tabs: the tab row kind stub was not written (see the patch line above): left out "
      .. table.concat(names, ", "))
  else
    if not apply("SkillTabs.RowKind", stub_request(code.row_kind, kept)) then
      VRFW.error("skill_tabs: the row kind stub was not written (see the patch line above): the tabs of "
        .. table.concat(names, ", ") .. " list no rows")
    end
    info("own row kinds: " .. table.concat(names, ", "))
    return
  end
  for i = #list, 1, -1 do
    for _, k in ipairs(kept) do
      if list[i] == k.tab then table.remove(list, i) break end
    end
  end
end

-- the window is data the table stub reads at each list build: a change writes the cell, no code (no thread is stopped)
local function write_window(start, count)
  if not WINDOW_CELL or count < 1 then return false end
  local ok, why = VRFW.memory.write("u32", WINDOW_CELL, start * 256 + count)
  if not ok then
    warn("tab window cell not written: " .. tostring(why))
    return false
  end
  WIN = { start, count }
  return true
end

local function start_tabs(d)
  if #d.tabs == 0 then return "no tab declarations" end
  local game, why = game_tabs()
  if not game then
    -- another mod's own patch of the same sites keeps the tab row; the declarations wait
    info(why .. ": the move list keeps that tab row; the declared tabs are not applied")
    return "off (" .. why .. ")"
  end
  local list = build_list(game, d.tabs)
  -- the list view makes one tab per category it knows and skips the others: a tab it skips would give every later
  -- plate the next tab's rows
  local builds, why_not = list_view_builds(d.schema)
  if not builds then
    warn(why_not .. ": the move list keeps the game's tabs")
    return "off (" .. why_not .. ")"
  end
  local own = own_row_kinds(list, builds, d.schema.list_view.free_bits)
  if #list == 0 then
    warn("every tab is hidden: the move list keeps the game's tabs")
    return "off (every tab hidden)"
  end
  -- the tab bar has one plate and one attach row per game tab: a longer row draws no tab and shifts the titles
  if #list > #game then
    local cut = {}
    for i = #game + 1, #list do
      cut[#cut + 1] = string.format("%d (%s)", list[i].category, tostring(list[i].from or "game"))
      list[i] = nil
    end
    warn(string.format("%d tabs declared, the tab bar holds %d: left out %s", #game + #cut, #game,
      table.concat(cut, ", ")))
  end
  write_row_kinds(d.schema, list, own)
  OWN_KINDS = {}
  for _, o in ipairs(own) do OWN_KINDS[#OWN_KINDS + 1] = { o.bit, o.category } end
  if #list == 0 then
    warn("every tab is hidden: the move list keeps the game's tabs")
    return "off (every tab hidden)"
  end
  local same = #list == #game
  for i, t in ipairs(list) do
    if t.category ~= game[i] then same = false end
  end
  -- groups: contiguous runs of the list (a group split by another tab keeps its first run)
  local groups, order = {}, {}
  for i, t in ipairs(list) do
    local names = { t.group }
    for _, extra in ipairs(type(t.groups) == "table" and t.groups or {}) do names[#names + 1] = extra end
    for _, g in ipairs(names) do
      local w = groups[g]
      if not w then
        groups[g] = { i - 1, 1, last = i }
        order[#order + 1] = g
      elseif not w.split and w.last == i - 1 then
        w[2], w.last = w[2] + 1, i
      else
        w.split = true
        warn(string.format("group %q: tab %d is not next to the group's other tabs: the window keeps its first run", g, t.category))
      end
    end
  end
  GROUPS, GROUP_ORDER = groups, order
  if same and #order == 0 then
    return "declarations change nothing: the game's tabs"
  end
  -- the stub's table: the list, zero-padded to the game's table size
  local bytes = {}
  for _, t in ipairs(list) do bytes[#bytes + 1] = t.category end
  while #bytes < #game do bytes[#bytes + 1] = 0 end
  -- the cell holds the whole list before the stub can read it (a count of 0 would never end the game's loop)
  WINDOW_CELL = VRFW.memory.buffer("skill_tabs.window", 4)
  if not WINDOW_CELL or not write_window(0, #list) then
    VRFW.error("skill_tabs: the tab window cell was not made: the move list keeps the game's tabs")
    return "off (no window cell)"
  end
  if not apply("SkillTabs.Table", { append = bytes, imm = { { at = 2, width = "u64", value = WINDOW_CELL } } }) then
    VRFW.error("skill_tabs: the tab table stub was not written (see the patch line above): the move list keeps the game's tabs")
    return "off (stub not written)"
  end
  TAB_ON = true
  LIST, HAS, INFO = {}, {}, {}
  -- the tabs whose rows the game fills no move card for: an own row kind, or a category its card fill does not know
  local looks, no_card = {}, {}
  for _, t in ipairs(list) do no_card[t] = in_ranges(t.category, d.schema.list_view.no_card or {}) end
  for _, k in ipairs(own) do no_card[k.tab] = true end
  for _, t in ipairs(list) do
    LIST[#LIST + 1] = t.category
    HAS[t.category] = true
    local atlas, sprite, sprite_off = tab_sprites(t)
    INFO[t.category] = {
      t.game and t.base or 0, t.icon or 0, atlas, sprite, sprite_off, id_or_zero(t.text), text_of(t.text), t.filter or 0,
      t.filter_group or 0, no_card[t] and 1 or 0, list_icon_of(t),
    }
    if not t.game and (t.icon == nil or t.text == nil) then
      warn(string.format("tab %d (%s): a new tab without `icon` / `text`: it borrows the first game tab of its kind's",
        t.category, tostring(t.from)))
    end
    if t.icon or t.icon_sprite or t.icon_image or t.text then looks[#looks + 1] = tostring(t.category) end
  end
  if #looks > 0 then
    info("tabs with a declared look: " .. table.concat(looks, " "))
  end
  local gs = {}
  for _, g in ipairs(order) do gs[#gs + 1] = string.format("%s %d+%d", g, groups[g][1], groups[g][2]) end
  return string.format("%d tab(s): %s (game: %s)%s", #LIST, table.concat(LIST, " "), table.concat(game, " "),
    #gs > 0 and ("; groups " .. table.concat(gs, ", ")) or "")
end

local function start_aura_list(d)
  if #d.hides == 0 then return "no aura list declarations" end
  local units = d.schema.code or {}
  local ut, us = units.aura_type, units.skill
  if type(ut) ~= "table" or type(us) ~= "table" then
    warn(d.schema.where .. ": [add.code.aura_type] / [add.code.skill] missing: the team aura list keeps the game's rows")
    return "off (no code units)"
  end
  local types, skills, seen_t, seen_s = {}, {}, {}, {}
  for _, h in ipairs(d.hides) do
    for _, t in ipairs(VRFW.aura_types(h.v.aura_types or {})) do
      if not seen_t[t] then seen_t[t] = true; types[#types + 1] = t end
    end
    for _, s in ipairs(h.v.skills or {}) do
      if not seen_s[s] then seen_s[s] = true; skills[#skills + 1] = s end
    end
  end
  if #types + #skills == 0 then return "aura list declarations hide nothing" end
  -- the stub's declared code (the game's own test) and its `je`, then one unit per value
  local head = units.head
  if type(head) ~= "table" or type(head.length) ~= "number" or type(head.jump) ~= "number" then
    warn(d.schema.where .. ": [add.code.head] missing: the team aura list keeps the game's rows")
    return "off (no code head)"
  end
  local head_len = head.length
  local append, refs, imm = {}, { { at = head.jump, branch = head.branch } }, {}
  local function unit(u, v)
    local at = head_len + #append
    for b in tostring(u.bytes):gmatch("%S+") do append[#append + 1] = b end
    imm[#imm + 1] = { at = at + u.value, width = u.width, value = v }
    refs[#refs + 1] = { at = at + u.jump, branch = u.branch }
  end
  for _, t in ipairs(types) do unit(ut, t) end
  for _, s in ipairs(skills) do unit(us, s) end
  if not apply("SkillTabs.AuraList", { append = table.concat(append, " "), refs = refs, imm = imm }) then
    VRFW.error("skill_tabs: the team aura list stub was not written (see the patch line above): the screen keeps the game's rows")
    return "off (stub not written)"
  end
  local ts, ss = {}, {}
  for _, t in ipairs(types) do ts[#ts + 1] = tostring(t) end
  for _, s in ipairs(skills) do ss[#ss + 1] = string.format("0x%04X%04X", math.floor(s / 65536), s % 65536) end
  return string.format("team aura list leaves out aura types %s and %d skill(s) %s", #ts > 0 and table.concat(ts, " ") or "none",
    #ss, table.concat(ss, " "))
end

-- () -> n, category 1 … category n (0: the service is off, the game's own tabs)
function SkillTabs.CmdTabs()
  if not TAB_ON then return 0 end
  return #LIST, table.unpack(LIST)
end

-- ([group]) -> start, count of the window in force; group: a name, "" / 0 = the whole list, k = the k-th group
function SkillTabs.CmdWindow(group)
  if not TAB_ON then
    local g = game_tabs()
    return 0, g and #g or 0
  end
  if group ~= nil then
    local w
    if group == "" or group == 0 then
      w = { 0, #LIST }
    elseif type(group) == "number" then
      local name = GROUP_ORDER[group]
      w = name and GROUPS[name] or nil
    else
      w = GROUPS[tostring(group)]
    end
    if not w then
      warn("CMND_VRFW_SKILL_TAB_WINDOW: no group " .. tostring(group) .. ": the whole list")
      w = { 0, #LIST }
    end
    if w[1] ~= WIN[1] or w[2] ~= WIN[2] then
      if not write_window(w[1], w[2]) then
        VRFW.error("skill_tabs: tab window " .. tostring(group) .. " not written (see the line above)")
      end
    end
  end
  return WIN[1], WIN[2]
end

-- (category) -> game index, icon, atlas, sprite, sprite off, text id, text, filter, filter group, no card (1: the
-- game fills no move card for the tab's rows: an own row kind, or a category its card fill does not know), list row icon (the crc32
-- of its `list_icon` sprite, 0 = none) (0: off / unknown)
function SkillTabs.CmdInfo(category)
  local c = tonumber(category)
  local i = TAB_ON and c and INFO[c] or nil
  if not i then return 0 end
  return table.unpack(i, 1, 11)
end

-- (category) -> the native list has that tab
function SkillTabs.CmdHas(category)
  local c = tonumber(category)
  if not c then return false end
  if TAB_ON then return HAS[c] == true end
  local g = game_tabs()
  for _, x in ipairs(g or {}) do
    if x == c then return true end
  end
  return false
end

-- The manuals table (item_config ITEM_SPECIAL_SKILL_INFO, the mods' rows included), its id and linked move columns.
local MANUAL_TABLE, MANUAL_ID, MANUAL_MOVE = "item/item_special_skill", "id", "linked"

-- { [move id] = true } of the evolution stages: every move a `VRFW.Hissatsu.Evolution` plays (docs/framework/hissatsu-evolution.md)
local function evolution_stages()
  local out = {}
  for _, r in ipairs(VRFW.hissatsu_evolutions.list()) do
    local move = VRFW.technique(r.plays)
    if type(move) == "number" then out[Id.unsigned(move)] = true end
  end
  return out
end

-- The aura commands' table: an aura the game has several commands of (one per player who wears it: Zhuge Liang for Sol
-- and for Bailong) has the same name, kind and aura character in each, as the ModManager tells them (auras/wearer.rs).
local AURA_TABLE, AURA_ID, AURA_SAME = "skill/aura_skill", "id", { "name_text", "c10", "aura_chara" }

-- { [aura command id] = the number the commands of its aura share }
local function aura_numbers()
  local out, numbers, n = {}, {}, 0
  local ok, rows = pcall(VRFW.table.rows, AURA_TABLE, { AURA_ID, table.unpack(AURA_SAME) })
  if not ok or type(rows) ~= "table" then
    warn(AURA_TABLE .. " not readable (" .. tostring(rows) .. "): every copy of an aura has its own locked row")
    return out
  end
  for _, r in ipairs(rows) do
    local cells = {}
    for i, name in ipairs(AURA_SAME) do cells[i] = tostring(r[name]) end
    local same = table.concat(cells, " ")
    if numbers[same] == nil then
      n = n + 1
      numbers[same] = n
    end
    out[Id.unsigned(r[AURA_ID])] = numbers[same]
  end
  return out
end

-- Reads the manuals once: CATALOG = every manual item no mod hides and whose move is not an evolution stage, an aura's
-- with its number (`item:number`; the locked rows' catalogue), STAGE_ITEMS = the manual items of the evolution stages (never listed); false when unreadable.
local function read_manuals()
  if CATALOG ~= nil then return true end
  local ok, rows = pcall(VRFW.table.rows, MANUAL_TABLE, { MANUAL_ID, MANUAL_MOVE })
  if not ok or type(rows) ~= "table" then
    VRFW.error("skill_tabs: " .. MANUAL_TABLE .. " not readable (" .. tostring(rows) .. "): no locked rows, evolution stages listed")
    return false
  end
  local hidden = VRFW.item.hidden_set()  -- the manuals a mod hides (`[[VRFW.Unobtainable]]`, an item `[[hide]]`)
  local stages = evolution_stages()
  local auras = aura_numbers()
  local ids, stage_ids, left_out = {}, {}, 0
  for _, r in ipairs(rows) do
    local id = tonumber(r[MANUAL_ID])
    if id ~= nil and id ~= 0 then
      local item = Id.unsigned(id)
      local move = Id.unsigned(r[MANUAL_MOVE])
      if stages[move] then
        stage_ids[#stage_ids + 1] = string.format("%.0f", item)
      elseif hidden[item] then
        left_out = left_out + 1
      else
        ids[#ids + 1] = auras[move] and string.format("%.0f:%d", item, auras[move]) or string.format("%.0f", item)
      end
    end
  end
  CATALOG, STAGE_ITEMS = table.concat(ids, ","), table.concat(stage_ids, ",")
  info(string.format("locked rows catalogue: %d manual item(s), %d hidden by a mod left out; %d evolution stage manual(s) never listed",
    #ids, left_out, #stage_ids))
  return true
end

-- () -> "bit:category,...", "item,item:number,...": the own row kinds and the catalogue of the ability list's locked rows
-- (CMND_VRFW_ABILITY_LIST_CATALOG, docs/framework/ability-list-locked.md); read once.
function SkillTabs.CmdLockedCatalog()
  if not read_manuals() then return "", "" end
  local kinds = {}
  for _, k in ipairs(OWN_KINDS) do kinds[#kinds + 1] = string.format("%d:%d", k[1], k[2]) end
  return table.concat(kinds, ","), CATALOG
end

local function start()
  local d = load_decls()
  if not d then return end
  if #d.tabs == 0 and #d.hides == 0 then
    if (d.skipped or 0) > 0 then
      info(string.format("off: %d declaration(s), none whose `when` holds: the game's tabs and team aura rows", d.skipped))
    else
      info("off: no mod declares a skill tab or a team aura row: the game's tabs and rows")
    end
    return
  end
  local a = start_tabs(d)
  local b = start_aura_list(d)
  info(string.format("on (%d left out by `when`): tabs: %s; %s", d.skipped or 0, a, b))
end

-- the evolution stages' manuals go to the ability lists at load, before any menu builds one
-- (docs/framework/ability-list-locked.md «Evolution stages»)
local function hide_stages()
  if not read_manuals() then return end
  local ok, kept = pcall(VRFW.native.ability_list_stages, STAGE_ITEMS)
  if not ok or kept == nil then
    warn("evolution stages not handed to the ability lists (" .. tostring(kept) .. "): they stay listed")
  end
end

-- the move lists' default order goes to the list sort at load (docs/framework/move-list-order.md): "item:rank,..." of
-- every manual, its move's rank in VRFW.catalogue.move_order
local function send_move_order()
  local ok, rows = pcall(VRFW.table.rows, MANUAL_TABLE, { MANUAL_ID, MANUAL_MOVE })
  if not ok or type(rows) ~= "table" then
    warn(MANUAL_TABLE .. " not readable (" .. tostring(rows) .. "): the move lists keep the game's default order")
    return
  end
  local okr, rank = pcall(VRFW.catalogue.move_order)
  if not okr or type(rank) ~= "table" then
    warn("move order not built (" .. tostring(rank) .. "): the move lists keep the game's default order")
    return
  end
  local pairs_text = {}
  for _, r in ipairs(rows) do
    local item, move = tonumber(r[MANUAL_ID]), r[MANUAL_MOVE]
    local k = move ~= nil and rank[Id.unsigned(move)] or nil
    if item ~= nil and item ~= 0 and k ~= nil then
      pairs_text[#pairs_text + 1] = string.format("%.0f:%d", Id.unsigned(item), k)
    end
  end
  local okn, kept = pcall(VRFW.native.ability_list_move_order, table.concat(pairs_text, ","))
  if not okn or kept == nil then
    warn("move order not handed to the list sort (" .. tostring(kept) .. "): the move lists keep the game's default order")
  end
end

start()
hide_stages()
send_move_order()
