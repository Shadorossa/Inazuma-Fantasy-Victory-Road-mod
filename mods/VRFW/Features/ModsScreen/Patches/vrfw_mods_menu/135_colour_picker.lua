-- The colour picker of a `colour` option (docs/framework/mods-panel.md «Colour rows»): in the list's place, sliders of hue,
-- saturation and brightness (VRFW.colour_pick), the row's ready colours, a preview and the #RRGGBB code. Its measures are
-- VRFW [config.colour_picker]; nothing is stored until Apply.
local Screen = VRFW.mods_screen
if Screen == nil then
  return
end
local BASE, C, CE, Call, Cut, Draw, FN, Fit = Screen.BASE, Screen.C, Screen.CE, Screen.call, Screen.cut, Screen.draw, Screen.FN, Screen.fit
local Hit, K, Keyboard, Log, Quad, RV = Screen.hit, Screen.K, Screen.keyboard, Screen.log, Screen.quad, Screen.RV
local SE_MOVE, SE_NG, SP, T, Txt = Screen.SE_MOVE, Screen.SE_NG, Screen.SP, Screen.T, Screen.txt
local L, mouse, ui = Screen.L, Screen.mouse, Screen.ui

local CP = {
  CONFIG = "colour_picker.",
  KEYS = {"swatch_side", "row_h", "row_gap", "label_w", "value_w", "segments", "marker_w", "marker_h", "preset_side",
          "preset_gap", "button_w", "button_gap", "hue_step", "percent_step", "big_step"},
  M = nil,                 -- the values of [config.colour_picker], read at the first opening (false: a key is missing)
  -- the picker's lines: the three sliders (VRFW.colour_pick.SLIDERS: their text keys) and the ready colours
  SLIDERS = {"set_colour_hue", "set_colour_saturation", "set_colour_brightness"},
}
CP.PRESETS = #CP.SLIDERS + 1

-- [config.colour_picker], read once; nil (logged) when a key is missing
local function Layout()
  if CP.M == nil then
    local l = {}
    for _, k in ipairs(CP.KEYS) do
      l[k] = VRFW.host.config_or_warn(BASE, CP.CONFIG .. k)
      if l[k] == nil then
        l = false
        break
      end
    end
    CP.M = l
  end
  return CP.M or nil
end

local function Ink(role)
  return CE.colour(role).hex
end

-- The picker on screen until A, B or one of its buttons: what was chosen (pick, back, act).
local function WaitPage(p)
  p.pick, p.back, p.act = nil, false, nil
  ui.page = p
  Draw()
  while p.pick == nil and not p.back and p.act == nil do
    coroutine.yield()
  end
  return p.pick, p.back, p.act
end

-- The presets of row r: its declared values in order (the registry's step walks them from before the first).
function RV.colour_presets(r)
  local out = {}
  local first = Call(RV.OPT.STEP, r.key, -1, 1)
  if type(first) ~= "number" or first < 0 then
    return out
  end
  local _, _, _, count = Call(RV.OPT.TEXT, r.key, first)
  local n = first
  repeat
    out[#out + 1] = n
    n = Call(RV.OPT.STEP, r.key, n, 1)
  until type(n) ~= "number" or n == first or #out >= (tonumber(count) or 1)
  return out
end

-- preset k of page p: the page takes its colour
local function Pick(p, k)
  if p.presets[k] ~= nil then
    p.preset = k
    p.colour:set(p.presets[k])
  end
end

-- one line's plate, outlined while it has the keys, and its label
local function Line(text, x, y, w, focused)
  local m = CP.M
  Quad("Q2", SP("row"), x, y, w, m.row_h, CE.colour("row").rgb)
  if focused then
    Quad("Q1", SP("ring"), x, y, w, m.row_h, CE.colour("accent").rgb)
    Quad("Q3", SP("cursor"), x - 13, y + m.row_h / 2 - 11, 17, 22, CE.colour("cursor").rgb)
  end
  Txt("TL", Cut(text, Fit(m.label_w - 30, L.TEXT)), x + 30, y + m.row_h / 2, L.TEXT, Ink("ink"))
end

-- slider i of page p on the line at x, y (w wide): label, the track in coloured pieces, its marker, its value
local function DrawSlider(p, i, x, y, w)
  local m = CP.M
  local focused, cy = p.line == i, y + m.row_h / 2
  Line(T(CP.SLIDERS[i]), x, y, w, focused)
  local tx, tw = x + m.label_w, w - m.label_w - m.value_w
  local step = tw / m.segments
  for k = 0, m.segments - 1 do
    CE.swatch("Q1", p.colour:track(i, (k + 0.5) / m.segments), tx + k * step, cy, step)
  end
  local at = tx + p.colour:fraction(i) * tw
  Quad("Q3", SP("flat"), math.floor(at - m.marker_w / 2), cy - m.marker_h / 2, m.marker_w, m.marker_h, CE.colour(focused and "accent" or "ink").rgb)
  Txt("TR", tostring(p.colour:shown(i)), x + w - 24, cy, L.TEXT, Ink("ink"))
  Hit(tx, y, tw, m.row_h, "cptrack" .. i, function()
    p.line = i
    p.colour:place(i, (mouse.x - tx) / tw)
    Draw()
  end)
end

-- the ready colours of page p on the line at x, y (w wide); the one chosen has an outline
local function DrawPresets(p, x, y, w)
  local m = CP.M
  local focused, cy, side = p.line == CP.PRESETS, y + m.row_h / 2, m.preset_side
  Line(T("set_colour_presets"), x, y, w, focused)
  for k, n in ipairs(p.presets) do
    local px = x + m.label_w + (k - 1) * (side + m.preset_gap)
    if px + side > x + w - 14 then
      break
    end
    if n == p.colour:get() then
      Quad("Q1", SP("flat"), px - 4, cy - side / 2 - 4, side + 8, side + 8, CE.colour("accent").rgb)
    end
    CE.swatch("Q3", n, px, cy, side)
    Hit(px, math.floor(cy - side / 2), side, side, "cppreset" .. k, function()
      p.line = CP.PRESETS
      Pick(p, k)
      Draw()
    end)
  end
end

-- The picker in the list's place: the option's name, its colour and code at the left, the lines at the right, the buttons
-- and the keys under them.
function Screen.draw_page()
  local p, m, list = ui.page, CP.M, L.LIST
  local x, y = list.ROW_X, list.TOP
  Quad("Q2", SP("row"), x, y, list.ROW_W, L.ROW.H, CE.colour("row").rgb)
  Txt("TL", Cut(p.title, Fit(list.ROW_W - 60, L.TEXT)), x + L.ROW.LABEL_X, y + L.ROW.H / 2, L.TEXT, Ink("ink"))
  y = y + L.ROW.H + 3 * list.GAP
  local n, side = p.colour:get(), m.swatch_side
  CE.swatch("Q1", n, x + 16, y + side / 2, side)
  Txt("TC", VRFW.colour_pick.hex(n), x + 16 + side / 2, y + side + 26, L.TEXT, Ink("panel_ink"))
  Txt("TC", T("set_now") .. ": " .. VRFW.colour_pick.hex(p.original), x + 16 + side / 2, y + side + 60, L.SMALL, Ink("panel_note"))
  local lx = x + side + 60
  local lw = x + list.ROW_W - lx
  for i = 1, #CP.SLIDERS do
    DrawSlider(p, i, lx, y, lw)
    y = y + m.row_h + m.row_gap
  end
  DrawPresets(p, lx, y, lw)
  y = y + m.row_h + m.row_gap + 10
  for i, b in ipairs({{"apply", function() p.act = "apply" end}, {"type", function() p.act = "type" end}, {"cancel", function() p.back = true end}}) do
    local bx, id = lx + (i - 1) * (m.button_w + m.button_gap), "cp" .. b[1]
    CE.plate("Q2", bx, y, m.button_w, L.ROW.H, i == 1, CE.colour(CE.hot(id) and "hover" or "value").rgb)
    Txt("TC", Cut(T("set_colour_" .. b[1]), Fit(m.button_w - 20, L.TEXT)), bx + m.button_w / 2, y + L.ROW.H / 2, L.TEXT,
        i == 1 and L.WHITE or Ink("ink"))
    Hit(bx, y, m.button_w, L.ROW.H, id, b[2])
  end
  y = y + L.ROW.H + 34
  if p.note ~= nil then
    Txt("TL", Cut(p.note, Screen.room(lw, L.SMALL, true)), lx, y, L.SMALL, Ink("accent"))
    y = y + 32
  end
  local keys = T("set_colour_keys", K.LEFT .. K.RIGHT, K.L1 .. K.R1, K.A, K.B, K.R3)
  Txt("TL", Cut(keys, Screen.room(lw, L.SMALL, true)), lx, y, L.SMALL, Ink("panel_note"))
end

-- keys inside the picker: up / down between the lines, left / right (L1 / R1 faster) on the focused one, R3 a code
function Screen.page_key(id)
  local p = ui.page
  if id == FN.UP or id == FN.DOWN then
    local line = p.line + (id == FN.UP and -1 or 1)
    if line < 1 or line > CP.PRESETS then
      return false
    end
    p.line = line
  elseif (id == FN.LEFT or id == FN.RIGHT or id == FN.ORDER_UP or id == FN.ORDER_DOWN) and p.line == CP.PRESETS then
    local k = (p.preset or 0) + ((id == FN.LEFT or id == FN.ORDER_UP) and -1 or 1)
    if p.presets[k] == nil then
      return false
    end
    Pick(p, k)
  elseif id == FN.LEFT or id == FN.RIGHT then
    p.colour:nudge(p.line, id == FN.LEFT and -1 or 1)
  elseif id == FN.ORDER_UP or id == FN.ORDER_DOWN then
    p.colour:nudge(p.line, (id == FN.ORDER_UP and -1 or 1) * CP.M.big_step)
  elseif id == FN.SEARCH then
    p.act = "type"
    return true
  else
    return false
  end
  funcLuaCommand(C.SE, SE_MOVE)
  Draw()
  return true
end

-- a code typed on the game's keyboard: the page takes it, or its note says why not
local function TypeCode(p)
  local q = Keyboard(VRFW.colour_pick.hex(p.colour:get()), "set_colour_code", 0, 7)
  if q == nil then
    return
  end
  local n = VRFW.colour_pick.parse(q)
  if n == nil then
    p.note = T("set_colour_bad", q)
    funcLuaCommand(C.SE, SE_NG)
    return
  end
  p.note = nil
  p.colour:set(n)
end

-- The picker of colour row r (inside a coroutine): Apply stores the colour shown (the row's confirm question first), B
-- or Cancel leaves the row as it was.
function RV.colour_flow(r)
  local v = RV.value(r)
  if v == nil or Layout() == nil then
    funcLuaCommand(C.SE, SE_NG)
    return
  end
  local p = {kind = "colour", title = RV.label(r), original = v, presets = RV.colour_presets(r), line = 1, sel = 1}
  p.colour = VRFW.colour_pick.new(v, {hue = CP.M.hue_step, percent = CP.M.percent_step})
  for k, n in ipairs(p.presets) do
    if n == v then
      p.preset = k
    end
  end
  local apply = false
  while true do
    local pick, back, act = WaitPage(p)
    if back then
      break
    elseif act == "type" then
      TypeCode(p)
    elseif act == "apply" or pick ~= nil then
      apply = true
      break
    end
  end
  ui.page = nil
  local n = p.colour:get()
  if apply and n ~= p.original then
    Log("colour picker", r.key, VRFW.colour_pick.hex(n))
    RV.commit(r, n)
  else
    Draw()
  end
end
