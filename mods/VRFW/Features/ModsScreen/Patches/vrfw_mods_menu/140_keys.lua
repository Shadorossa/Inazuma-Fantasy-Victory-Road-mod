-- mods_menu (VRFW): what every key of the Mods screen does, and the bottom guide that says it (docs/framework/mods-panel.md
-- «Keys»). 100_mods_screen.lua reads the keys and calls these.
local Screen = VRFW.mods_screen
if Screen == nil then
  return
end
local C, CE, Crc, Draw, I, Keyboard = Screen.C, Screen.CE, Screen.crc, Screen.draw, Screen.I, Screen.keyboard
local RV, SE_MOVE, SE_NG, SE_OK, StartCo = Screen.RV, Screen.SE_MOVE, Screen.SE_NG, Screen.SE_OK, Screen.start_co
local TextId, ui = Screen.text_id, Screen.ui

local function Refuse()
  funcLuaCommand(C.SE, SE_NG)
end

-- The load order page's mod with the keys, nil elsewhere.
local function OrderMod()
  if ui.view == nil or ui.view.kind ~= "order" then
    return nil
  end
  local r = CE.view_rows(ui.view)[ui.view.sel]
  return r and r.mod or nil
end

-- A (or a click) on option r: the next value, the colour picker, the switch of a module.
function CE.act_on(r)
  if r.kind == "colour" and select(2, RV.value(r)) then
    funcLuaCommand(C.SE, SE_OK)
    StartCo(function() RV.colour_flow(r) end)
  else
    RV.change(r, 1)
  end
end

-- A: the focused row or button.
function CE.decide()
  if ui.zone == "cover" then
    CE.press(CE.cover_button(CE.buttons()))
    return
  end
  local rows, st = CE.current()
  local r = rows[st.sel]
  if r ~= nil and r.act ~= nil then
    r.act()
  else
    Refuse()
  end
end

local function ArrowCover(dx, dy)
  local rows = CE.buttons()
  CE.cover_button(rows)
  if dy > 0 and ui.crow == #rows then
    ui.zone = "list"
  elseif dy ~= 0 and rows[ui.crow + dy] ~= nil then
    -- the rows end at the same edge: the same place counted from the right
    local from_right = #rows[ui.crow] - ui.cbtn
    ui.crow = ui.crow + dy
    ui.cbtn = math.max(1, #rows[ui.crow] - from_right)
  elseif dx ~= 0 and rows[ui.crow][ui.cbtn + dx] ~= nil then
    ui.cbtn = ui.cbtn + dx
  else
    Refuse()
    return
  end
  funcLuaCommand(C.SE, SE_MOVE)
  Draw()
end

-- The arrows: up / down between rows, left / right the option's value.
function CE.arrow(dx, dy)
  if ui.zone == "cover" then
    ArrowCover(dx, dy)
  elseif dy ~= 0 then
    CE.move_row(dy)
  else
    local r = CE.focused_option()
    if r ~= nil then
      RV.change(r, dx)
    else
      Refuse()
    end
  end
end

-- L1 / R1: the section before / after; on the load order page the mod one place earlier / later.
function CE.shoulder(d)
  if ui.view ~= nil and ui.view.kind == "order" then
    Screen.order(OrderMod(), d)
    return
  end
  local s, k, all = CE.section()
  if ui.query ~= "" or ui.view ~= nil then
    CE.open_section(s)              -- nothing of the column was open: back to its section
  else
    CE.open_section(all[(k - 1 + d) % #all + 1])
  end
end

-- Start: up to the cover's buttons and back.
function CE.cover_key()
  ui.zone = ui.zone == "cover" and "list" or "cover"
  funcLuaCommand(C.SE, SE_MOVE)
  Draw()
end

-- Y: the option back to its default value; a module's page; the options of the load order page's mod; the switch of the
-- addon of the addons' list.
function CE.default_key()
  local r, m, addon = CE.focused_option(), OrderMod(), CE.focused_addon()
  if addon ~= nil then
    StartCo(function() Screen.toggle(addon) end)
  elseif m ~= nil then
    funcLuaCommand(C.SE, SE_OK)
    CE.open_mod(m.id)
  elseif r == nil then
    Refuse()
  elseif r.module ~= nil then
    funcLuaCommand(C.SE, SE_OK)
    CE.open_view("info", r.module.id)
  else
    RV.restore(r)
  end
end

-- L3: the rows on screen back to their default values (a section, a search, everything changed); a page's filter.
function CE.filter_key()
  if ui.view ~= nil then
    if not CE.view_filter(ui.view) then
      Refuse()
    end
    return
  end
  local rows = {}
  for _, r in ipairs((CE.current())) do
    rows[#rows + 1] = r.option
  end
  RV.restore_all(rows, ui.query ~= "" and ui.query or CE.section().label)
end

-- X: the next sorting of the load order page.
function CE.sort_key()
  if ui.view ~= nil and ui.view.kind == "order" then
    ui.sort = ui.sort % #Screen.SORTS + 1
    ui.view.sel, ui.view.top = 1, 0
    RV.cache[ui.view] = nil
    funcLuaCommand(C.SE, SE_MOVE)
    Draw()
  else
    Refuse()
  end
end

-- R3: writes the search: the options', or the one of the page on screen.
function CE.search_key()
  local own = ui.view ~= nil and CE.view_search(ui.view) or nil
  funcLuaCommand(C.SE, SE_OK)
  StartCo(function()
    local q = Keyboard(own ~= nil and own.query or ui.query, "kb_search", Screen.RT_SEARCH, 24)
    if q ~= nil and own ~= nil then
      own.set(q)
    elseif q ~= nil then
      ui.query, ui.view, ui.zone = q, nil, "list"
      ui.list = {sel = 1, top = 0}
    end
    Draw()
  end)
end

-- B: one step back inside the screen (the cover, a page, the search, an addon to their list); false when there is none.
function CE.back()
  if ui.zone == "cover" then
    ui.zone = "list"
  elseif ui.view ~= nil and not ui.view.home then
    CE.close_view()
  elseif ui.query ~= "" then
    ui.query = ""
    ui.list = {sel = 1, top = 0}
  else
    return CE.back_to_addons()
  end
  return true
end

-- The bottom guide: what the keys do where they are: {text id, key glyph id, command, gap} in order.
function CE.guide()
  local out, keys = {}, VRFW.menu_keys
  local function add(text, glyph, cmd, gap)
    local id = text == "" and 0 or TextId(text)
    if id ~= nil and glyph ~= nil then
      out[#out + 1] = {id, glyph, Crc(cmd), gap}
    end
  end
  -- two keys with one text
  local function pair(text, a, b, cmd_a, cmd_b)
    add("", a, cmd_a)
    add(text, b, cmd_b, 54)
  end
  local view = ui.view
  if ui.zone == "cover" then
    add("sc_select", I.I_ENTER, "CMD_ENTER")
  elseif view ~= nil and view.kind == "order" then
    pair("g_order", I.I_L1, I.I_R1, "CMD_FUNCL1", "CMD_FUNCR1")
    add("g_toggle", I.I_ENTER, "CMD_ENTER")
    add("tab_settings", I.I_Y, "CMD_FUNC3")
    add("g_filter", TextId("key_l3"), "CMD_FUNC5")
    add("g_sort", keys.GLYPH_FUNC4, "CMD_FUNC4")
  else
    pair("g_section", I.I_L1, I.I_R1, "CMD_FUNCL1", "CMD_FUNCR1")
    if view ~= nil then
      if view.kind == "addons" then
        add("sc_select", I.I_ENTER, "CMD_ENTER")
        add("g_toggle", I.I_Y, "CMD_FUNC3")
      elseif CE.view_filters(view) then
        add("g_filter", TextId("key_l3"), "CMD_FUNC5")
      end
      return out
    end
    local r = CE.focused_option()
    if r == nil then
      return out
    end
    pair("g_value", TextId("key_left"), TextId("key_right"), "CMD_LEFT", "CMD_RIGHT")
    add(r.module ~= nil and "g_details" or "set_default", I.I_Y, "CMD_FUNC3")
    add((ui.query ~= "" or CE.section().id == RV.CHANGED) and "g_reset_all" or "g_reset_section", TextId("key_l3"), "CMD_FUNC5")
  end
  return out
end
