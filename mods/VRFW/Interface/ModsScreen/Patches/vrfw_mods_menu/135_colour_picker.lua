-- The colour picker of a `colour` settings row (docs/framework/mods-panel.md «Colour rows»): a page over the settings with
-- hue / saturation / brightness sliders, the row's presets, a preview swatch and the #RRGGBB code. Its measures are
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
  -- the picker's lines: the three sliders (their channel, text key, range shown) and the presets
  SLIDERS = {{key = "h", text = "set_colour_hue", max = 360}, {key = "s", text = "set_colour_saturation", max = 100},
             {key = "v", text = "set_colour_brightness", max = 100}},
}
CP.PRESETS = #CP.SLIDERS + 1

-- [config.colour_picker], read once; nil (logged) when a key is missing
local function Layout()
  if CP.L == nil then
    local l = {}
    for _, k in ipairs(CP.KEYS) do
      l[k] = Call(VRFW.commands.VRFW_CONFIG_GET, BASE, CP.CONFIG .. k)
      if l[k] == nil then
        Log("colour picker: [config.colour_picker]", k, "missing: no picker")
        l = false
        break
      end
    end
    CP.L = l
  end
  return CP.L or nil
end

-- 0xRRGGBB of hue h (degrees), saturation s and value v (0..1)
local function ToRgb(h, s, v)
  local c = v * s
  local hp = (h % 360) / 60
  local x = c * (1 - math.abs(hp % 2 - 1))
  local r, g, b = 0, 0, 0
  if hp < 1 then
    r, g = c, x
  elseif hp < 2 then
    r, g = x, c
  elseif hp < 3 then
    g, b = c, x
  elseif hp < 4 then
    g, b = x, c
  elseif hp < 5 then
    r, b = x, c
  else
    r, b = c, x
  end
  local m = v - c
  local function byte(t)
    return math.floor((t + m) * 255 + 0.5)
  end
  return byte(r) * 65536 + byte(g) * 256 + byte(b)
end

-- hue (degrees), saturation and value (0..1) of 0xRRGGBB
local function ToHsv(n)
  local r, g, b = math.floor(n / 65536) % 256 / 255, math.floor(n / 256) % 256 / 255, math.floor(n) % 256 / 255
  local hi, lo = math.max(r, g, b), math.min(r, g, b)
  local d = hi - lo
  local h = 0
  if d > 0 then
    if hi == r then
      h = 60 * (((g - b) / d) % 6)
    elseif hi == g then
      h = 60 * ((b - r) / d + 2)
    else
      h = 60 * ((r - g) / d + 4)
    end
  end
  return h, hi > 0 and d / hi or 0, hi
end

local function Hex(n)
  return string.format("#%06X", math.floor(n))
end

-- the colour the page shows now: the colour it was given (a preset, a code, the stored one) until a slider moves
local function Current(p)
  return p.rgb or ToRgb(p.h, p.s, p.v)
end

-- the page's colour becomes n (its channels follow)
local function SetColour(p, n)
  p.rgb = math.floor(n)
  p.h, p.s, p.v = ToHsv(n)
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

-- slider i of page p moves by d steps (its step from [config.colour_picker])
local function Nudge(p, i, d)
  local L = CP.L
  local s = CP.SLIDERS[i]
  p.rgb = nil
  if s.key == "h" then
    p.h = (p.h + d * L.hue_step) % 360
  else
    p[s.key] = math.max(0, math.min(1, p[s.key] + d * L.percent_step / 100))
  end
end

-- slider i of page p takes the place f (0..1) of its track
local function Place(p, i, f)
  p.rgb = nil
  f = math.max(0, math.min(1, f))
  if CP.SLIDERS[i].key == "h" then
    p.h = f * 359
  else
    p[CP.SLIDERS[i].key] = f
  end
end

-- where slider i of page p stands on its track (0..1)
local function Fraction(p, i)
  local k = CP.SLIDERS[i].key
  return k == "h" and p.h / 360 or p[k]
end

-- the colour of segment f (0..1) of slider i's track: the hue at full colour, the others at the page's other channels
local function SegmentColour(p, i, f)
  local k = CP.SLIDERS[i].key
  if k == "h" then
    return ToRgb(f * 360, 1, 1)
  elseif k == "s" then
    return ToRgb(p.h, f, p.v)
  end
  return ToRgb(p.h, p.s, f)
end

-- preset k of page p: the page takes its colour
local function Pick(p, k)
  if p.presets[k] ~= nil then
    p.preset = k
    SetColour(p, p.presets[k])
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
  local s = CP.SLIDERS[i]
  local focused = p.line == i
  local cy = y + L.row_h / 2
  Plate(x, y, w, L.row_h, focused)
  Txt("TL", (focused and "" or "[CB]") .. Cut(T(s.text), Fit(L.label_w - 30, L.label_scale)) .. (focused and "" or "[C]"), x + 24, cy, L.label_scale)
  local tx, tw = x + L.label_w, w - L.label_w - L.value_w
  local step = tw / L.segments
  for k = 0, L.segments - 1 do
    Txt("TC", L.swatch_glyph, tx + (k + 0.5) * step, cy, L.segment_scale, 1, SegmentColour(p, i, (k + 0.5) / L.segments))
  end
  local mx = tx + Fraction(p, i) * tw
  Quad("Q3", SP(focused and "cyan" or "blue"), math.floor(mx - L.marker_w / 2), y + L.row_h - L.marker_h, L.marker_w, L.marker_h)
  if focused then
    Quad("Q3", SP("set_arr_l"), tx - 24, math.floor(cy - 10), 12, 20)
    Quad("Q3", SP("set_arr_r"), tx + tw + 12, math.floor(cy - 10), 12, 20)
  end
  local shown = math.floor(Fraction(p, i) * s.max + 0.5) % (s.key == "h" and s.max or (s.max + 1))
  Txt("TL", (focused and "" or "[CB]") .. tostring(shown) .. (focused and "" or "[C]"), tx + tw + 36, cy, L.label_scale)
  Hit(tx, y, tw, L.row_h, "cptrack" .. i, function()
    p.line = i
    Place(p, i, (mouse.x - tx) / tw)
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
    local on = n == Current(p)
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
  CE.round_box("Q2", "white", "disc_white", wx, wy, L.width, L.height, L.radius)
  Quad("P1", SP("hbar"), wx, wy, L.width, L.bar_h)
  Txt("PL", Cut(p.title, Fit(L.width - 2 * L.pad, L.title_scale)), wx + L.pad, wy + L.bar_h / 2, L.title_scale)
  local top = wy + L.bar_h + L.pad
  -- the swatch and the code (the stored colour under it)
  local n = Current(p)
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
  local keys = T("set_colour_keys", {lr = K.LEFT .. K.RIGHT, fast = K.L1 .. K.R1, a = K.A, b = K.B, code = K.R3})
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
    Nudge(p, p.line, id == FN.LEFT and -1 or 1)
  elseif id == FN.ORDER_UP or id == FN.ORDER_DOWN then
    Nudge(p, p.line, (id == FN.ORDER_UP and -1 or 1) * L.big_step)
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
  local q = Keyboard(Hex(Current(p)), "set_colour_code", 0, 7)
  if q == nil then
    return
  end
  local hex = string.match(q, "^#?(%x%x%x%x%x%x)$")
  if hex == nil then
    p.note = T("set_colour_bad", {code = q})
    funcLuaCommand(C.SE, SE_NG)
    return
  end
  p.note = nil
  SetColour(p, tonumber(hex, 16))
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
  SetColour(p, v)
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
  local n = Current(p)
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
