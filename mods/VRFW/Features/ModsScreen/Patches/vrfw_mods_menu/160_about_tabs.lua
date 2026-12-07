local Screen = VRFW.mods_screen
if Screen == nil then
  return
end
local C, CE, Call, Crc, Cut, Fit = Screen.C, Screen.CE, Screen.call, Screen.crc, Screen.cut, Screen.fit
local DrawScrollbar, G, Int, Quad, SE_MOVE = Screen.draw_scrollbar, Screen.G, Screen.int, Screen.quad, Screen.SE_MOVE
local SE_NG, SP, Str, T, Txt, Width, Wrap = Screen.SE_NG, Screen.SP, Screen.str, Screen.T, Screen.txt, Screen.width, Screen.wrap
local BASE, Literal, ui = Screen.BASE, Screen.literal, Screen.ui

-- The «About» and «Credits» tabs (docs/framework/mods-panel.md «About and Credits»): the framework's version, every
-- installed mod, the third-party notices of [config.mods_screen.credits] and, when the build carries DLSS, NVIDIA's
-- attribution in a plate of its own (NVIDIA RTX SDKs licence §7.1(b), §7.3(b); docs/framework/upscaler.md «Attribution»).
local AB = {
  ATTRIBUTION = Crc("CMND_VRFW_MM_ATTRIBUTION"),
  -- the box and its rows: the Problems tab's places
  X = 22, W = 1856, ROW_H = 58, STEP = 62, SB_X = 1886, GAP = 28,
  -- the attribution plate: inner margin, line scale and pitch, gap under the logo
  PAD = 26, LINE_SCALE = 0.7, LINE_STEP = 40, LOGO_GAP = 18,
  attribution = nil,   -- {uses, marks, path, sprite, w, h}, false without DLSS; read once per language
  attribution_lang = nil,
}

-- NVIDIA's attribution in the screen's language, or nil when the build has no DLSS.
local function Attribution()
  local lang = Screen.lang()
  if AB.attribution == nil or AB.attribution_lang ~= lang then
    local built, uses, marks, path, sprite, w, h = Call(AB.ATTRIBUTION, lang)
    AB.attribution = built == true and {uses = Str(uses), marks = Str(marks), path = Str(path), sprite = Str(sprite), w = Int(w), h = Int(h)} or false
    AB.attribution_lang = lang
  end
  return AB.attribution or nil
end

-- The lines of the attribution plate wrapped to its width, and the plate's height.
local function AttributionLayout(a)
  local room = Fit(AB.W - 2 * AB.PAD, AB.LINE_SCALE)
  local lines = {}
  for _, s in ipairs({a.uses, a.marks}) do
    for _, l in ipairs(Wrap(Literal(s), room, 3)) do
      lines[#lines + 1] = l
    end
  end
  local logo_h = (a.path ~= "" and a.h > 0) and (a.h + AB.LOGO_GAP) or 0
  return lines, 2 * AB.PAD + logo_h + #lines * AB.LINE_STEP
end

-- NVIDIA's attribution at top y: a white plate with only the logo and the licence's lines, centred.
local function DrawAttribution(a, y)
  local lines, h = AttributionLayout(a)
  Quad("Q2", SP("white"), AB.X, y, AB.W, h)
  local cx, ty = AB.X + AB.W / 2, y + AB.PAD
  if a.path ~= "" and a.h > 0 then
    Quad("Q1", Crc(a.sprite), cx - a.w / 2, ty, a.w, a.h, 1, CE.texture(a.path))
    ty = ty + a.h + AB.LOGO_GAP
  end
  for i, l in ipairs(lines) do
    Txt("TC", "[CN]" .. l .. "[C]", cx, ty + (i - 0.5) * AB.LINE_STEP, AB.LINE_SCALE)
  end
  return h
end

-- A header plate: the title at the left, a grey note after it.
local function DrawHead(y, title, note)
  local cy = y + AB.ROW_H / 2
  Quad("Q2", SP("row_head"), AB.X, y, AB.W, AB.ROW_H)
  local t = Cut(title, Fit(AB.W - 600, 0.82))
  Txt("TL", t, AB.X + 28, cy, 0.82)
  if note ~= nil and note ~= "" then
    Txt("TL", "[CWG]" .. Cut(note, 24) .. "[C]", AB.X + 28 + Width(t, 0.82) + 18, cy + 2, 0.6)
  end
end

-- A line plate: the name, its version and who made it.
local function DrawItem(y, name, sub)
  Quad("Q2", SP("lplate"), AB.X, y, AB.W, AB.ROW_H)
  Txt("TL", "[CB]" .. Cut(name, Fit(AB.W - 120, 0.68)) .. "[C]", AB.X + 28, y + 18, 0.68)
  if sub ~= "" then
    Txt("TL", "[CWG]" .. Cut(sub, Fit(AB.W - 120, 0.54)) .. "[C]", AB.X + 28, y + 42, 0.54)
  end
end

-- «v1.2 · by X» of a mod (each part only when the mod gives it).
local function ModLine(m)
  local parts = {}
  if m.version ~= "" then parts[#parts + 1] = "v" .. Literal(m.version) end
  if m.author ~= "" then parts[#parts + 1] = T("credits_by", Literal(m.author)) end
  return table.concat(parts, " · ")
end

-- The third-party notices of [config.mods_screen.credits]: {name, owner, licence text}, in the declared order.
local function Notices()
  local function list(key)
    local t = table.pack(Call(VRFW.commands.VRFW_CONFIG_GET, BASE, "mods_screen.credits." .. key))
    if t.n == 1 and type(t[1]) ~= "string" then return {} end
    return t
  end
  local names, owners, licences = list("notice_names"), list("notice_owners"), list("notice_licences")
  local out = {}
  for i = 1, #names do
    out[#out + 1] = {name = Str(names[i]), owner = Str(owners[i]), licence = T(Str(licences[i]))}
  end
  return out
end

-- The Credits rows: {head = title, note}, {item = name, sub} or {attribution = a, span = slots}.
local function CreditRows()
  local rows = {}
  local base = Screen.base_mod()
  rows[#rows + 1] = {head = T("credits_framework")}
  if base ~= nil then
    rows[#rows + 1] = {item = Literal(base.name ~= "" and base.name or base.id), sub = ModLine(base)}
  end
  local own = {}
  for _, m in ipairs(Screen.mods()) do
    if m.family == nil then own[#own + 1] = m end
  end
  rows[#rows + 1] = {head = T("credits_mods"), note = tostring(#own)}
  for _, m in ipairs(own) do
    rows[#rows + 1] = {item = Literal(m.name ~= "" and m.name or m.id), sub = ModLine(m)}
  end
  local notices = Notices()
  if #notices > 0 then
    rows[#rows + 1] = {head = T("credits_notices")}
    for _, n in ipairs(notices) do
      rows[#rows + 1] = {item = Literal(n.name), sub = Literal(n.owner) .. " · " .. n.licence}
    end
  end
  local a = Attribution()
  if a ~= nil then
    local _, h = AttributionLayout(a)
    rows[#rows + 1] = {attribution = a, span = math.ceil((h + AB.GAP) / AB.STEP)}
  end
  return rows
end

-- The row slots the box shows.
local function Visible()
  return math.floor((G.BOX_BOTTOM - G.BOX_PAD - G.LIST_Y) / AB.STEP)
end

-- The last first row that still fills the box.
local function MaxTop(rows, vis)
  local used = 0
  for i = #rows, 1, -1 do
    used = used + (rows[i].span or 1)
    if used > vis then
      return i
    end
  end
  return 0
end

local function DrawBox()
  CE.round_box("Q0", "navy", "disc_navy", G.BOX_X, G.BOX_Y, AB.SB_X + 18 - G.BOX_X, G.BOX_BOTTOM - G.BOX_Y, G.BOX_R)
end

-- Internal: the «Credits» tab: the rows from ui.ctop down, as many as the box holds, with the scroll bar.
function CE.draw_credits()
  DrawBox()
  local rows = CreditRows()
  local vis = Visible()
  ui.ctop = math.max(0, math.min(ui.ctop or 0, MaxTop(rows, vis)))
  local slot = 0
  for n = ui.ctop + 1, #rows do
    local r = rows[n]
    local span = r.span or 1
    if slot + span > vis then
      break
    end
    local y = G.LIST_Y + slot * AB.STEP
    if r.head ~= nil then
      DrawHead(y, r.head, r.note)
    elseif r.item ~= nil then
      DrawItem(y, r.item, r.sub)
    else
      DrawAttribution(r.attribution, y + AB.GAP)
    end
    slot = slot + span
  end
  DrawScrollbar(#rows, ui.ctop, math.min(vis, #rows), AB.SB_X, G.LIST_Y, vis * AB.STEP - (AB.STEP - AB.ROW_H), function(f)
    ui.ctop = f
  end)
end

-- Internal: the «Credits» tab's keys: d rows down (up when negative), clamped; a sound either way.
function CE.credits_move(d)
  local rows = CreditRows()
  local top = math.max(0, math.min((ui.ctop or 0) + d, MaxTop(rows, Visible())))
  if top == (ui.ctop or 0) then
    funcLuaCommand(C.SE, SE_NG)
    return
  end
  funcLuaCommand(C.SE, SE_MOVE)
  ui.ctop = top
  Screen.draw()
end

-- Internal: the «Credits» tab's page step (left / right).
function CE.credits_page()
  return Visible()
end

-- Internal: the «About» tab: the framework's name and version, what it is, and NVIDIA's attribution below it.
function CE.draw_about()
  DrawBox()
  local base = Screen.base_mod()
  local y = G.LIST_Y
  DrawHead(y, base ~= nil and Literal(base.name ~= "" and base.name or base.id) or BASE, base ~= nil and base.version ~= "" and ("v" .. Literal(base.version)) or nil)
  y = y + AB.STEP
  local lines = Wrap(T("about_desc"), Fit(AB.W - 2 * AB.PAD, AB.LINE_SCALE), 4)
  local h = 2 * AB.PAD + #lines * AB.LINE_STEP
  Quad("Q2", SP("white"), AB.X, y, AB.W, h)
  for i, l in ipairs(lines) do
    Txt("TL", "[CN]" .. l .. "[C]", AB.X + AB.PAD, y + AB.PAD + (i - 0.5) * AB.LINE_STEP, AB.LINE_SCALE)
  end
  local a = Attribution()
  if a ~= nil then
    DrawAttribution(a, y + h + AB.GAP)
  end
end
