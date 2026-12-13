-- The colour picker of a `colour` settings row (docs/framework/mods-panel.md «Colour rows»): a page over the settings with
-- hue / saturation / brightness sliders (VRFW.colour_pick), the row's presets, a preview swatch and the #RRGGBB code. Its measures are
-- VRFW [config.colour_picker]; nothing is stored until Apply.
local Screen = VRFW.mods_screen
if Screen == nil then
  return
end
local BASE, C, CE, Call, Cut, Draw, FN, Fit = Screen.BASE, Screen.C, Screen.CE, Screen.call, Screen.cut, Screen.draw, Screen.FN, Screen.fit
local G, Hit, K, Keyboard, Log, Quad, RV = Screen.G, Screen.hit, Screen.K, Screen.keyboard, Screen.log, Screen.quad, Screen.RV
local SE_MOVE, SE_NG, SP, Str, T, Txt = Screen.SE_MOVE, Screen.SE_NG, Screen.SP, Screen.str, Screen.T, Screen.txt
local mouse, ui = Screen.mouse, Screen.ui

local CP = {
  CONFIG = "colour_picker.",
  KEYS = {"width", "height", "radius", "pad", "bar_h", "title_scale", "swatch_side", "swatch_glyph", "swatch_scale",
          "hex_scale", "row_h", "row_gap", "label_w", "value_w", "label_scale", "segments", "segment_scale", "marker_w",
          "marker_h", "preset_side", "preset_gap", "preset_scale", "button_w", "button_h", "button_gap", "button_scale",
          "hue_step", "percent_step", "big_step", "note_scale"},
  L = nil,                 -- the values of [config.colour_picker], read at the first opening (false: a key is missing)
  -- the picker's lines: the three sliders (VRFW.colour_pick.SLIDERS: their text keys) and the presets
  SLIDERS = {"set_colour_hue", "set_colour_saturation", "set_colour_brightness"},
}
CP.PRESETS = #CP.SLIDERS + 1

-- [config.colour_picker], read once; nil (logged) when a key is missing
local function Layout()
  if CP.L == nil then
    local l = {}
    for _, k in ipairs(CP.KEYS) do
      l[k] = VRFW.host.config_or_warn(BASE, CP.CONFIG .. k)
      if l[k] == nil then
        l = false
        break
      end
    end
    CP.L = l
  end
  return CP.L or nil
end

local function Hex(n)
  return VRFW.colour_pick.hex(n)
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

-- one line's plate (the settings row's start and body), lit while it has the keys
local function Plate(x, y, w, h, focused)
  local sel = focused and "_sel" or ""
  Quad("Q1", SP("set_l" .. sel), x, y, RV.ROW.CAP_W, h)
  Quad("Q1", SP("set_m" .. sel), x + RV.ROW.CAP_W, y, w - RV.ROW.CAP_W, h)
end

-- a button of the picker: its plate and text, lit under the pointer
local function Button(id, text, x, y, act)
  local L = CP.L
  Quad("Q1", SP(mouse.hot == id and "set_val_sel" or "set_val"), x, y, L.button_w, L.button_h)
  Txt("TC", Cut(text, Fit(L.button_w - 20, L.button_scale)), x + L.button_w / 2, y + L.button_h / 2, L.button_scale)
  Hit(x, y, L.button_w, L.button_h, id, act)
end

-- slider i of page p on the line at x, y (w wide): label, the track in coloured segments, its marker, its value
local function DrawSlider(p, i, x, y, w)
  local L = CP.L
  local focused = p.line == i
  local cy = y + L.row_h / 2
  Plate(x, y, w, L.row_h, focused)
  Txt("TL", (focused and "" or "[CB]") .. Cut(T(CP.SLIDERS[i]), Fit(L.label_w - 30, L.label_scale)) .. (focused and "" or "[C]"), x + 24, cy, L.label_scale)
  local tx, tw = x + L.label_w, w - L.label_w - L.value_w
  local step = tw / L.segments
  for k = 0, L.segments - 1 do
    Txt("TC", L.swatch_glyph, tx + (k + 0.5) * step, cy, L.segment_scale, 1, p.colour:track(i, (k + 0.5) / L.segments))
  end
  local mx = tx + p.colour:fraction(i) * tw
  Quad("Q3", SP(focused and "cyan" or "blue"), math.floor(mx - L.marker_w / 2), y + L.row_h - L.marker_h, L.marker_w, L.marker_h)
  if focused then
    Quad("Q3", SP("set_arr_l"), tx - 24, math.floor(cy - 10), 12, 20)
    Quad("Q3", SP("set_arr_r"), tx + tw + 12, math.floor(cy - 10), 12, 20)
  end
  Txt("TL", (focused and "" or "[CB]") .. tostring(p.colour:shown(i)) .. (focused and "" or "[C]"), tx + tw + 36, cy, L.label_scale)
  Hit(tx, y, tw, L.row_h, "cptrack" .. i, function()
    p.line = i
    p.colour:place(i, (mouse.x - tx) / tw)
    Draw()
  end)
end

-- the presets line of page p at x, y (w wide): label and one swatch per preset, the focused one lit
local function DrawPresets(p, x, y, w)
  local L = CP.L
  local focused = p.line == CP.PRESETS
  local cy = y + L.row_h / 2
  Plate(x, y, w, L.row_h, focused)
  Txt("TL", (focused and "" or "[CB]") .. Cut(T("set_colour_presets"), Fit(L.label_w - 30, L.label_scale)) .. (focused and "" or "[C]"), x + 24, cy, L.label_scale)
  local side = L.preset_side
  for k, n in ipairs(p.presets) do
    local px = x + L.label_w + (k - 1) * (side + L.preset_gap)
    if px + side > x + w then
      break
    end
    local on = n == p.colour:get()
    Quad("Q1", SP((on or (focused and p.preset == k)) and "set_val_sel" or "set_val"), px, math.floor(cy - side / 2), side, side)
    Txt("TC", L.swatch_glyph, px + side / 2, cy, L.preset_scale, 1, n)
    Hit(px, math.floor(cy - side / 2), side, side, "cppreset" .. k, function()
      p.line = CP.PRESETS
      Pick(p, k)
      Draw()
    end)
  end
end

-- The picker page: the window over the settings area, its swatch and code at the left, the lines at the right, the
-- buttons and the keys at the bottom.
local function DrawColour(p)
  local L = CP.L
  local x0, y0, x1, y1 = G.LIST_X, G.BOX_Y, G.WIN_X + G.WIN_W, G.BOX_BOTTOM
  Quad("Q0", SP("night"), x0, y0, x1 - x0, y1 - y0, G.BACKDROP_ALPHA)
  local wx, wy = math.floor((x0 + x1 - L.width) / 2), math.floor((y0 + y1 - L.height) / 2)
  CE.round_box("Q2", "white", wx, wy, L.width, L.height, L.radius)
  Quad("P1", SP("hbar"), wx, wy, L.width, L.bar_h)
  Txt("PL", Cut(p.title, Fit(L.width - 2 * L.pad, L.title_scale)), wx + L.pad, wy + L.bar_h / 2, L.title_scale)
  local top = wy + L.bar_h + L.pad
  -- the swatch and the code (the stored colour under it)
  local n = p.colour:get()
  local sx = wx + L.pad
  Quad("Q1", SP("set_val"), sx, top, L.swatch_side, L.swatch_side)
  Txt("TC", L.swatch_glyph, sx + L.swatch_side / 2, top + L.swatch_side / 2, L.swatch_scale, 1, n)
  Txt("TC", "[CB]" .. Hex(n) .. "[C]", sx + L.swatch_side / 2, top + L.swatch_side + 30, L.hex_scale)
  Txt("TC", "[CWG]" .. T("set_now") .. ": " .. Hex(p.original) .. "[C]", sx + L.swatch_side / 2, top + L.swatch_side + 66, L.note_scale)
  -- the lines
  local lx = sx + L.swatch_side + L.pad
  local lw = wx + L.width - L.pad - lx
  for i = 1, #CP.SLIDERS do
    DrawSlider(p, i, lx, top + (i - 1) * (L.row_h + L.row_gap), lw)
  end
  DrawPresets(p, lx, top + #CP.SLIDERS * (L.row_h + L.row_gap), lw)
  if p.note ~= nil then
    Txt("TL", "[CY]" .. Cut(p.note, Fit(lw, L.note_scale)) .. "[C]", lx, top + CP.PRESETS * (L.row_h + L.row_gap) + 10, L.note_scale)
  end
  -- the buttons and the keys
  local by = wy + L.height - L.pad - L.button_h - 40
  local bw = 3 * L.button_w + 2 * L.button_gap
  local bx = wx + math.floor((L.width - bw) / 2)
  Button("cpapply", T("set_colour_apply"), bx, by, function() p.act = "apply" end)
  Button("cptype", T("set_colour_type"), bx + L.button_w + L.button_gap, by, function() p.act = "type" end)
  Button("cpcancel", T("set_colour_cancel"), bx + 2 * (L.button_w + L.button_gap), by, function() p.back = true end)
  local keys = T("set_colour_keys", K.LEFT .. K.RIGHT, K.L1 .. K.R1, K.A, K.B, K.R3)
  Txt("TL", "[CWG]" .. Cut(keys, Fit(L.width - 2 * L.pad, L.note_scale)) .. "[C]", wx + L.pad, wy + L.height - L.pad - 10, L.note_scale)
end

-- keys inside the picker: up / down between the lines, left / right (L1 / R1 faster) on the focused one, R3 a code
local function ColourKey(p, id)
  local L = CP.L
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
    p.colour:nudge(p.line, (id == FN.ORDER_UP and -1 or 1) * L.big_step)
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
  local q = Keyboard(Hex(p.colour:get()), "set_colour_code", 0, 7)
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
  local saved = ui.popup
  ui.popup = nil
  local p = {kind = "colour", title = (RV.set_label(r)), original = v, presets = RV.colour_presets(r), line = 1, sel = 1, items = {}}
  p.colour = VRFW.colour_pick.new(v, {hue = CP.L.hue_step, percent = CP.L.percent_step})
  for k, n in ipairs(p.presets) do
    if n == v then
      p.preset = k
    end
  end
  local apply = false
  while true do
    local pick, back, act = Screen.wait_page(p)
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
  ui.popup = saved
  local n = p.colour:get()
  if apply and n ~= p.original then
    Log("colour picker", r.key, Hex(n))
    RV.commit(r, n)
  else
    Draw()
  end
end

local ListDraw, ListKey = Screen.draw_page, Screen.page_key
-- Internal: for 100_mods_screen.lua: the page on screen, a list page or a colour picker
function Screen.draw_page()
  if ui.page.kind == "colour" then
    DrawColour(ui.page)
  else
    ListDraw()
  end
end
-- Internal: for 100_mods_screen.lua: a key on the page on screen
function Screen.page_key(id)
  if ui.page.kind == "colour" then
    return ColourKey(ui.page, id)
  end
  return ListKey(id)
end
