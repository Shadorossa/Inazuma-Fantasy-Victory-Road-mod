-- mods_menu (VRFW): the options of the installed mods: their rows, sections, values and what a key does to them
-- (docs/framework/mods-panel.md). Nothing here draws. What was read is kept in RV.cache until a mod changes, the values
-- until one is stored.
local Screen = VRFW.mods_screen
if Screen == nil then
  return
end
local Ask, BASE, C, Call, Crc, Draw = Screen.ask, Screen.BASE, Screen.C, Screen.call, Screen.crc, Screen.draw
local CE, Fold, INFO, Log, ModById, RV = Screen.CE, Screen.fold, Screen.INFO, Screen.log, Screen.mod_by_id, Screen.RV
local SE_MOVE, SE_NG, StartCo, Str, T = Screen.SE_MOVE, Screen.SE_NG, Screen.start_co, Screen.str, Screen.T
local TextIdKey = Screen.text_id_key

-- the value steps and texts the colour picker walks (135_colour_picker.lua)
RV.OPT = {STEP = Crc("CMND_VRFW_OPTION_STEP"), TEXT = Crc("CMND_VRFW_OPTION_TEXT")}
-- the sections that are not a category of the rows
RV.CHANGED, RV.MODULES = "changed", "modules"
-- in the place of a mod's id: every mod of mods/Addon together (no mod id has an «@»)
RV.ADDONS = "@addons"
-- the most values a row shows side by side; more go in the box with arrows
RV.MAX_CHOICES = 7

-- What `make` answers, read once per RV.cache under `key`.
local function Kept(key, make)
  local v = RV.cache[key]
  if v == nil then
    v = make()
    RV.cache[key] = v
  end
  return v
end

-- every row of the settings registry the Mods screen lists in the game's language, through the one reader of the rows
-- (VRFW.option_rows, Features/MenuEngine/Patches/all/083_option_rows.lua), each with its mod (`from`)
local function AllRows()
  return Kept("option_rows", function()
    return VRFW.option_rows.list(Screen.lang() or Call(C.LANG) or 1)
  end)
end

-- The rows mod m declares itself: {its options, its internal modules (the options its mod.toml lists as modules)}.
local function OwnRows(m)
  return Kept("own:" .. m.id, function()
    local inner = {}
    for _, key in ipairs(m.internal or {}) do
      inner[key] = true
    end
    local out = {options = {}, modules = {}}
    for _, o in ipairs(AllRows()) do
      if o.mod == m.id then
        o.from = m
        local list = inner[o.key] and out.modules or out.options
        list[#list + 1] = o
      end
    end
    return out
  end)
end

-- adds to `out` the options of mod m and of its switched-on module mods
local function AddRows(out, m)
  for _, o in ipairs(OwnRows(m).options) do
    out[#out + 1] = o
  end
  for _, mm in ipairs(m.modules or {}) do
    if mm.enabled then
      AddRows(out, mm)
    end
  end
end

-- the switched-on mods in the order they load, the framework first (a module mod comes with its parent)
function RV.active_mods()
  local out = {}
  for _, m in ipairs(Screen.mods()) do
    if m.enabled and m.family == nil then
      out[#out + 1] = m
    end
  end
  table.sort(out, function(a, b)
    local pa, pb = a.pos > 0 and a.pos or math.huge, b.pos > 0 and b.pos or math.huge
    if pa ~= pb then
      return pa < pb
    end
    return a.order < b.order
  end)
  local base = Screen.base_mod()
  if base ~= nil then
    table.insert(out, 1, base)
  end
  return out
end

-- The addons: the switched-on ones in load order, then the others.
function RV.addons()
  return Kept("addons", function()
    local out = {}
    for _, m in ipairs(RV.active_mods()) do
      if RV.is_addon(m) then
        out[#out + 1] = m
      end
    end
    for _, m in ipairs(Screen.mods()) do
      if not m.enabled and m.family == nil and RV.is_addon(m) then
        out[#out + 1] = m
      end
    end
    return out
  end)
end

-- the mods whose options `id` stands for: one mod, the switched-on addons (RV.ADDONS), every switched-on mod (nil)
local function ModsOf(id)
  if id ~= RV.ADDONS then
    return id ~= nil and {ModById(id)} or RV.active_mods()
  end
  local out = {}
  for _, m in ipairs(RV.addons()) do
    if m.enabled then
      out[#out + 1] = m
    end
  end
  return out
end

-- The options of mod `id` (nil = of every switched-on mod, RV.ADDONS = of the addons) by section
-- (VRFW.option_rows.by_section).
function RV.rows(id)
  return Kept("rows:" .. (id or ""), function()
    local out = {}
    for _, m in ipairs(ModsOf(id)) do
      AddRows(out, m)
    end
    return VRFW.option_rows.by_section(out)
  end)
end

-- The modules of mod `id`: {module = its module mod, key} or one of its options that is a module.
function RV.module_rows(id)
  return Kept("modules:" .. (id or ""), function()
    local m, out = (id ~= nil and id ~= RV.ADDONS) and ModById(id) or nil, {}
    if m ~= nil then
      for _, mm in ipairs(m.modules or {}) do
        out[#out + 1] = {module = mm, key = mm.id, from = m}
      end
      for _, o in ipairs(OwnRows(m).modules) do
        out[#out + 1] = o
      end
    end
    return out
  end)
end

-- (value, changeable): nil for a row with its own Lua behaviour or a value nobody answers
function RV.value(r)
  if r.module ~= nil then
    return r.module.enabled and 1 or 0, RV.module_need(r.module) == nil or r.module.enabled
  end
  local values = Kept("values", function() return {} end)
  local v = values[r.key]
  if v == nil then
    v = table.pack(VRFW.option_rows.value(r))    -- enabled_if not met / parent off: shown greyed, no changes
    values[r.key] = v
  end
  return v[1], v[2]
end

-- A stored value may open, close or change other rows, and may be the theme of the screen itself.
local function ValuesChanged()
  RV.cache.values = nil
  CE.forget_colours()
end

-- The text of value v, its 0-based position among the row's values and how many it has (nil, nil without a value list).
function RV.fmt(r, v)
  if r.module ~= nil then
    return T(v == 1 and "module_on" or "module_off"), v, 2
  end
  return VRFW.option_rows.text(r, v)
end

-- The values of row r in order while they are few enough to stand side by side (RV.MAX_CHOICES), else nil.
function RV.choices(r)
  local v = RV.value(r)
  if v == nil or r.kind == "colour" then
    return nil
  end
  return Kept("choices:" .. r.key, function()
    local _, at, count = RV.fmt(r, v)
    if at == nil or count < 2 or count > RV.MAX_CHOICES then
      return false
    elseif r.module ~= nil then
      return {0, 1}
    end
    local out, n = {}, v
    for _ = 1, count do
      local _, place = RV.fmt(r, n)
      if place == nil then
        return false
      end
      out[place + 1] = n
      n = VRFW.option_rows.step(r, n, 1)
      if n == nil then
        return false
      end
    end
    return #out == count and out or false
  end) or nil
end

-- What the value of row r says: it is not the default one, and it waits for a restart.
function RV.row_state(r)
  if r.module ~= nil then
    return false, r.module.pending
  end
  local v = RV.value(r)
  return r.default ~= nil and v ~= nil and v ~= r.default, VRFW.option_rows.pending(r, v)
end

-- How many of `rows` the player changed.
function RV.count_changed(rows)
  local n = 0
  for _, r in ipairs(rows) do
    if (RV.row_state(r)) then
      n = n + 1
    end
  end
  return n
end

-- The label of row r (a module's: its name).
function RV.label(r)
  if r.module ~= nil then
    return INFO.module_name(r.module)
  end
  local label = VRFW.option_rows.label(r)
  return string.match(label, "^%[[^%]]+%]%s*(.+)$") or label   -- "[Group] Name": its section already says the group
end

-- The name of the section of row r ("" for a row without one).
function RV.section_name(r)
  return r.category ~= nil and r.category ~= 0 and VRFW.option_rows.text_of(r.category, "") or ""
end

-- The explanation of row r: its help, and what it needs when it only acts with another row or cannot be changed now.
function RV.help(r)
  local mm = r.module
  if mm ~= nil then
    local need = RV.module_need(mm)
    local s = INFO.description(mm)
    s = s ~= "" and s or T("no_desc")
    return need ~= nil and (T("module_needs", need) .. ". " .. s) or s
  end
  local s = VRFW.option_rows.help(r)
  if s == "" then
    local id = TextIdKey(r.key .. "_help")
    s = id ~= nil and Str(Call(C.TEXT_GET, id)) or ""
  end
  if s == "" then
    s = T("set_no_help")
  end
  local _, live = RV.value(r)
  if r.parent ~= nil and (not r.nested or not live) then
    for _, o in ipairs(AllRows()) do
      if o.key == r.parent then
        return T("set_depends", RV.label(o)) .. " " .. s
      end
    end
  end
  return s
end

-- The value lines of row r's explanation: {text, value, value waits for a restart}.
function RV.facts(r)
  local v = RV.value(r)
  local _, pending = RV.row_state(r)
  local out = {}
  if v ~= nil then
    out[#out + 1] = {T("set_now"), (RV.fmt(r, v))}
    if r.default ~= nil then
      out[#out + 1] = {T("set_default"), (RV.fmt(r, r.default))}
    end
    if r.original ~= nil then
      out[#out + 1] = {T("set_original"), (RV.fmt(r, r.original))}
    end
  end
  out[#out + 1] = {T("set_applies"), T((r.restart or r.module ~= nil) and "set_on_restart" or "set_no_restart"), pending}
  return out
end

-- The sections of mod `id` (nil = every mod): {id, icon, label, rows, changed}, «changed by you» first, then the mod's
-- modules, then the sections its options are in.
function RV.sections(id)
  local kept = Kept("sections:" .. (id or ""), function()
    local icons = {}
    local keys = table.pack(VRFW.host.config_optional(BASE, "mods_screen.sections.order", "string"))
    local names = table.pack(VRFW.host.config_optional(BASE, "mods_screen.sections.icons", "string"))
    for i = 1, keys.n do
      icons[VRFW.ids.unsigned(Crc(Str(keys[i])))] = names[i]
    end
    local other = VRFW.host.config_optional(BASE, "mods_screen.sections.other_icon", "string")
    local out, last = {}, nil
    out[1] = {id = RV.CHANGED, label = T("sec_changed"), rows = {},
              icon = VRFW.host.config_optional(BASE, "mods_screen.sections.changed_icon", "string")}
    local modules = RV.module_rows(id)
    if #modules > 0 then
      out[2] = {id = RV.MODULES, label = T("tab_modules"), rows = modules,
                icon = VRFW.host.config_optional(BASE, "mods_screen.sections.modules_icon", "string")}
    end
    for _, r in ipairs(RV.rows(id)) do
      if last == nil or last.id ~= r.category then
        local name = RV.section_name(r)
        last = {id = r.category, rows = {}, icon = icons[VRFW.ids.unsigned(r.category)] or other,
                label = name ~= "" and name or T("tab_settings")}
        out[#out + 1] = last
      end
      last.rows[#last.rows + 1] = r
    end
    return out
  end)
  local all = Kept("values", function() return {} end)
  if all[kept] == nil then       -- counted again after a value changed
    all[kept] = true
    local mine = {}
    for _, s in ipairs(kept) do
      if s.id ~= RV.CHANGED then
        s.changed = RV.count_changed(s.rows)
        for _, r in ipairs(s.rows) do
          if (RV.row_state(r)) then
            mine[#mine + 1] = r
          end
        end
      end
    end
    kept[1].rows, kept[1].changed = mine, 0
  end
  return kept
end

-- How many options mod `id` (nil = every mod) has, and how many the player changed.
function RV.counts(id)
  local s = RV.sections(id)
  local modules = 0
  for _, r in ipairs(RV.module_rows(id)) do
    modules = modules + (r.module == nil and 1 or 0)
  end
  return #RV.rows(id) + modules, #s[1].rows
end

-- The rows of mod `id` (nil = every mod) whose name or explanation has `query` in it (no accents, no capitals).
function RV.search(id, query)
  local q, out = Fold(query), {}
  for _, rows in ipairs({RV.rows(id), RV.module_rows(id)}) do
    for _, r in ipairs(rows) do
      if string.find(Fold(RV.label(r) .. " " .. RV.help(r)), q, 1, true) ~= nil then
        out[#out + 1] = r
      end
    end
  end
  return out
end

-- The sound and the drawing after a try to change row r (ok: value n was stored).
local function Changed(r, n, ok)
  funcLuaCommand(C.SE, ok and SE_MOVE or SE_NG)
  if ok then
    ValuesChanged()
    Log("setting", r.key, tostring(n))
  end
  Draw()
end

-- Stores value n of row r (inside a coroutine when the row asks first).
function RV.commit(r, n)
  Changed(r, n, VRFW.option_rows.commit(r, n, Ask))
end

-- Puts row r at value n: a module is switched, a row that asks first asks, a row that cannot change only sounds.
function RV.pick(r, n)
  local v, live = RV.value(r)
  if not live or v == nil or n == nil or n == v then
    if r.module ~= nil and not live then
      Screen.toast(T("module_needs", RV.module_need(r.module)))
    end
    Changed(r, n, false)
  elseif r.module ~= nil then
    RV.toggle(r.module)
  elseif VRFW.option_rows.confirm(r) ~= nil then
    StartCo(function() RV.commit(r, n) end)
  else
    RV.commit(r, n)
  end
end

-- The value of row r one step in direction d.
function RV.change(r, d)
  local v = RV.value(r)
  if r.module ~= nil then
    RV.pick(r, 1 - v)
  else
    RV.pick(r, v ~= nil and VRFW.option_rows.step(r, v, d) or nil)
  end
end

-- Row r back to its default value.
function RV.restore(r)
  RV.pick(r, (RV.row_state(r)) and r.default or nil)
end

-- After a yes, every changed row of `rows` (the section or the mod called `name`) back to its default value; a row that
-- cannot change now keeps its value.
function RV.restore_all(rows, name)
  local changed = {}
  for _, r in ipairs(rows) do
    local _, live = RV.value(r)
    if live and (RV.row_state(r)) then
      changed[#changed + 1] = r
    end
  end
  if #changed == 0 then
    funcLuaCommand(C.SE, SE_NG)
    return
  end
  StartCo(function()
    if Ask(T("set_reset_section_ask", #changed, name)) then
      for _, r in ipairs(changed) do
        VRFW.option_rows.store(r, r.default)
      end
      ValuesChanged()
      Log("settings", name, "defaults", #changed)
    end
    Draw()
  end)
end

-- The rows the settings profile sets: those of its sections ([config.mods_screen.profile]) that say the game's own value.
local function ProfileRows()
  return Kept("profile", function()
    local sections, out = {}, {}
    local keys = table.pack(VRFW.host.config_optional(BASE, "mods_screen.profile.sections", "string"))
    for i = 1, keys.n do
      sections[VRFW.ids.unsigned(Crc(Str(keys[i])))] = true
    end
    for _, r in ipairs(RV.rows(nil)) do
      if r.original ~= nil and r.default ~= nil and sections[VRFW.ids.unsigned(r.category)] then
        out[#out + 1] = r
      end
    end
    return out
  end)
end

-- The settings profile in force, as the text name of its choice; nil when no option belongs to it.
function RV.profile_text()
  local rows = ProfileRows()
  if #rows == 0 then
    return nil
  end
  local recommended, original = true, true
  for _, r in ipairs(rows) do
    local v = RV.value(r)
    recommended = recommended and v == r.default
    original = original and v == r.original
  end
  return T((recommended and "set_profile_recommended") or (original and "set_profile_original") or "set_profile_own")
end

-- Asks for a settings profile (inside a coroutine): the game's own values, or the recommended ones; Back changes nothing.
function RV.profile_flow()
  local _, chosen = Ask(T("set_profile_ask"), {buttons = {TextIdKey("mods_menu.set_profile_original"),
                                                          TextIdKey("mods_menu.set_profile_recommended")}})
  if chosen == 0 or chosen == 1 then
    local n = 0
    for _, r in ipairs(ProfileRows()) do
      local want = chosen == 0 and r.original or r.default
      local v, live = RV.value(r)
      if live and v ~= nil and v ~= want and VRFW.option_rows.store(r, want) then
        n = n + 1
      end
    end
    ValuesChanged()
    funcLuaCommand(C.SE, SE_MOVE)
    Log("settings", "profile", chosen == 0 and "original" or "recommended", n)
  end
  Draw()
end
