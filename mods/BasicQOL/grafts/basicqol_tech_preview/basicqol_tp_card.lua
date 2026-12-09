-- live player (CMND_VRFW_ANIM_PREVIEW / CMND_VRFW_ANIM_LIVE_*), the cast held by chara_model_only_view_menu
BasicQOL = BasicQOL or {}
BasicQOL.tech_preview = {
  CMD = @crc:CMND_BASICQOL_TECH_PREVIEW@, CFG_CMD = @crc:CMND_BASICQOL_TECH_PREVIEW_CFG@,
  PREVIEW = @crc:CMND_VRFW_ANIM_PREVIEW@, PREVIEW_CAST = @crc:CMND_VRFW_ANIM_PREVIEW_CAST@,
  CAST = @crc:CMND_BASICQOL_TECH_PREVIEW_CAST@, RESERVE = @crc:CMND_RESERVE_EVENT@,
  LIVE_RUN = @crc:CMND_VRFW_ANIM_LIVE_RUN@, LIVE_TICK = @crc:CMND_VRFW_ANIM_LIVE_TICK@,
  LIVE_CTL = @crc:CMND_VRFW_ANIM_LIVE_CTL@, LIVE_WINDOW = @crc:CMND_VRFW_ANIM_LIVE_WINDOW@,
  LIVE_VIEW = @crc:CMND_VRFW_ANIM_LIVE_VIEW@,
  KEY = @crc:CMD_BASICQOL_TECH_PREVIEW@, FUNCTION = @crc:BasicQOL.TechPreview.Play@,
  ACTION = "BasicQOL.TechPreview.Play",  -- its input action (focus = "row": VRFW.focus.acts)
  EXIST_MENU = @crc:CMND_IS_EXIST_MENU_OBJECT@, LVIS = @crc:CMND_SET_LAYER_VISIBLE@,
  LIST_COUNT = VRFW.commands.LIST_COUNT, ITEM_TO_SKILL = VRFW.commands.ITEM_TO_SKILL,
  SUSPEND = VRFW.commands.MENU_SUSPEND, RESUME = VRFW.commands.MENU_RESUME, HIDE = VRFW.commands.MENU_HIDE, SHOW = VRFW.commands.MENU_SHOW, CROSS = VRFW.commands.CROSS_CALL,
  OPEN_MENU = @crc:CMND_OPEN_MENU_OBJECT@, CLOSE_MENU = @crc:CMND_CLOSE_MENU_OBJECT@, MENU_OPENING = VRFW.commands.IS_OPENING_MENU_OBJECT,
  BGM_STOP = @crc:CMND_BGM_STOP@, BGM_RESUME = @crc:CMND_BGM_RESUME@, FADE = VRFW.commands.FADE, IS_FADE = @crc:CMND_BRIGHT_IS_FADE@, CRAFT = @crc:CMND_EXEC_CRAFT_OBJ_ID@,
  CHARA_INFO = VRFW.commands.CHARA_STATUS, PARAM_TO_CHARA = VRFW.commands.PARAM_TO_CHARA,
  TEAM_SET_INFO = VRFW.commands.GET_TEAM_SET_INFO, TEAM_CHARA_INDEX = @crc:CMND_GET_TEAM_CHARA_INDEX@,
  SHIRT_NUMBER = @crc:CMND_REJECT_ALIGN_HUMAN@,
  GUIDE_TEXT = @crc:basicqol_tech_preview@, GUIDE_GLYPH = @crc:basicqol_tech_preview_key@,
  CARD = @crc:team02_02_skill_detail_info@,
  LIST = @crc:team05_03_ability_list@, TAB = @crc:cmn06_20_list_tab_item@,
  ITEM = @crc:team08_02_ability_list_item@,
  -- the button guides the preview's entry joins: the list screens' and the shop's (the shop's technique search names
  -- the same two: one attach per screen takes them all)
  GUIDES = {@crc:mainmenu01_06_base_button_guide@, @crc:shopmenu01_06_base_button_guide@},
  FOCUSED_ROW = VRFW.commands.FOCUSED_ROW, FOCUS_INDEX = VRFW.commands.FOCUS_INDEX,
  READY_KEY = @crc:basicqol_tp_model_ready@,
  skill = 0, plans = {}, busy = false, co = nil, cfg = nil,
  -- TEMP (techpreview list position): list calls still to log after a preview's restore
  trace = 0,
}

-- TEMP (techpreview list position): the list's place, "tab t row r cell c first f" (first shown row = row - cell,
-- the engine's window rule, VRFW.equip_grid)
function BasicQOL.tech_preview.list_place()
  local T = BasicQOL.tech_preview
  local tab = VRFW.host.menu_command(T.FOCUS_INDEX, T.TAB)
  local row = VRFW.host.menu_command(T.FOCUSED_ROW, T.LIST)
  local cell = VRFW.host.menu_command(T.FOCUS_INDEX, T.ITEM)
  local first = (type(row) == "number" and type(cell) == "number") and (row - cell) or "?"
  return "tab " .. tostring(tab) .. " row " .. tostring(row) .. " cell " .. tostring(cell) .. " first " .. tostring(first)
end

-- TEMP (techpreview list position): one line per list call after a restore, until `trace` runs out
function BasicQOL.tech_preview.trace_list(point, a1, a2)
  local T = BasicQOL.tech_preview
  if T.trace <= 0 then return end
  T.trace = T.trace - 1
  T.log("TEMP list after", point, tostring(a1), tostring(a2), T.list_place())
end

-- an unsigned 32-bit id as 8 hex digits (string.format of a number above 2^31 is not safe in the game's Lua)
function BasicQOL.tech_preview.hex(v)
  return VRFW.ids.hex_text(v):sub(3)
end

function BasicQOL.tech_preview.log(...)
  local t = {}
  for i = 1, select("#", ...) do t[#t + 1] = tostring((select(i, ...))) end
  BasicQOL.tech_preview.logger = BasicQOL.tech_preview.logger or VRFW.logger.new("basicqol_tech_preview")
  BasicQOL.tech_preview.logger(table.concat(t, " "))
end

-- config.toml [tech_preview] through the script (nil until it answers)
function BasicQOL.tech_preview.read_config()
  if BasicQOL.tech_preview.cfg == nil then
    local c = VRFW.host.command(BasicQOL.tech_preview.CFG_CMD)
    if type(c) == "table" then BasicQOL.tech_preview.cfg = c end
  end
  return BasicQOL.tech_preview.cfg
end

local function Has(m)
  local r = VRFW.host.menu_command(BasicQOL.tech_preview.EXIST_MENU, m)
  return r == true
end

-- "" when the dock is the menu-scene one (config need_any / off_with), else why not
function BasicQOL.tech_preview.context()
  local c = BasicQOL.tech_preview.read_config()
  if c == nil then return "no config answer (scripts busy or off)" end
  for _, m in ipairs(c.off_with or {}) do
    if Has(m) then return "off with menu " .. BasicQOL.tech_preview.hex(m) .. " open" end
  end
  for _, m in ipairs(c.need_any or {}) do
    if Has(m) then return "" end
  end
  return "not over the menu-scene team dock"
end

function BasicQOL.tech_preview.plan(skill)
  local p = BasicQOL.tech_preview.plans[skill]
  if p ~= nil then return p end
  local go, ev, hdl, name, body, cat, how = VRFW.host.command(BasicQOL.tech_preview.CMD, skill)
  if go == nil then return nil end
  if go ~= 1 then
    -- A list row may give the item id of the move.
    local s2 = VRFW.host.command(BasicQOL.tech_preview.ITEM_TO_SKILL, skill)
    if type(s2) == "number" and s2 ~= 0 and s2 ~= skill then
      local go2, ev2, hdl2, name2, body2, cat2, how2 = VRFW.host.command(BasicQOL.tech_preview.CMD, s2)
      if go2 == 1 then
        go, ev, hdl, name, body, cat, how = go2, ev2, hdl2, name2, body2, cat2, how2
      end
    end
  end
  p = {ok = go == 1, event = ev, hdl = hdl, name = name, body = body, category = cat, how = how}
  BasicQOL.tech_preview.plans[skill] = p
  return p
end

-- Whether the move card is shown, asked again only after input news or an event of the card (its setup, open, close,
-- a show or hide of it): the list's retail row fill shows or hides a row icon on every row every frame, which drops
-- every kept shown answer, so the card was asked every frame (owner log 2026-12-05: ~35,000 IS_LAYER_VISIBLE).
function BasicQOL.tech_preview.card_up()
  local T = BasicQOL.tech_preview
  local news = VRFW.input_news.version()
  if news ~= T.card_news then
    T.card_news, T.card_shown = news, nil
  end
  if T.card_shown == nil then
    T.card_shown = VRFW.host.layers.shown(T.CARD, 0) == true
  end
  return T.card_shown
end

-- An event that may show or hide the card: it is asked again at the next look.
function BasicQOL.tech_preview.card_changed(layer)
  if layer == BasicQOL.tech_preview.CARD then
    BasicQOL.tech_preview.card_shown = nil
  end
end

-- the guide entry shows (and the key plays) for a special move with a cut-in while the card is up, over the menu-scene
-- dock, and the focused thing is the row (not a model a mod shows for it: that row's press is the model's, VRFW.focus.acts)
function BasicQOL.tech_preview.want()
  local T = BasicQOL.tech_preview
  if T.busy or T.skill == 0 then return false end
  if not VRFW.focus.acts(T.ACTION) then return false end
  if not T.card_up() then return false end
  if T.ctx_skill ~= T.skill then
    T.ctx_skill, T.ctx = T.skill, T.context()
  end
  if T.ctx ~= "" then return false end
  local p = T.plan(T.skill)
  return p ~= nil and p.ok
end

-- A press of the preview key (the list's input row sends its function to OnFunction): played on the next Step while
-- the guide entry is wanted.
function BasicQOL.tech_preview.request()
  BasicQOL.tech_preview.requested = true
end

local function PlayFailed(e)
  local T = BasicQOL.tech_preview
  T.log("play failed:", e)
  T.co = nil
  T.restore("error")
end

function BasicQOL.tech_preview.step()
  local T = BasicQOL.tech_preview
  if T.co ~= nil then
    local ok, e = coroutine.resume(T.co)
    if not ok then
      PlayFailed(e)
    elseif coroutine.status(T.co) == "dead" then
      T.co = nil
    end
    return
  end
  if T.requested ~= true then return end
  T.requested = false
  if not T.want() then return end
  T.co = coroutine.create(T.play)
  local ok, e = coroutine.resume(T.co, T.skill)
  if not ok then
    PlayFailed(e)
  end
end

local function Wait(frames, cond)
  for _ = 1, frames do
    if cond() then return true end
    coroutine.yield()
  end
  return cond()
end

local function FadeWait()
  Wait(120, function() return funcLuaCommand(BasicQOL.tech_preview.IS_FADE) ~= true end)
end

-- the chara model id of a squad member's handle (nil when it has none)
local function ModelOf(hdl)
  local T = BasicQOL.tech_preview
  local base = VRFW.host.command(T.CHARA_INFO, hdl, 4)
  local model = VRFW.host.command(T.PARAM_TO_CHARA, base or 0)
  if type(model) ~= "number" or model == 0 then return nil end
  return model
end

-- Look flags of a menu model's kit (retail SetupCharaModel): the keeper version of the kit, the captain's armband.
local KEEPER_FLAG, CAPTAIN_FLAG = 2, 8
-- CMND_GET_TEAM_SET_INFO fields: the set's kit (uniform id), whether a member is the captain.
local KIT_FIELD, CAPTAIN_FIELD = 7, 8
-- CMND_REJECT_ALIGN_HUMAN item: a member's shirt number.
local NUMBER_ITEM = 2

-- The kit a squad member wears in team set `set` in his role (`keeper`): { uniform, number, flags }, as the team dock's
-- model view dresses him; the card look run time then gives the team's kit combination or keeper swap for that role.
-- His worn outfit, else his switched-on card look, wins over the kit (VRFW.worn_look). `uniform` is an unsigned 32-bit
-- id (a crc, often from 2^31 up). nil when the set has no kit and he wears no look of his own.
local function KitOf(set, hdl, keeper)
  local T = BasicQOL.tech_preview
  if type(set) ~= "number" or set < 0 then return nil end
  local flags = keeper and KEEPER_FLAG or 0
  local okk, kit = VRFW.host.command(T.TEAM_SET_INFO, set, 0, KIT_FIELD)
  local uniform = VRFW.ids.unsigned(VRFW.worn_look(hdl, okk == true and type(kit) == "number" and kit or 0, flags))
  if uniform == 0 then return nil end
  local hasc, captain = VRFW.host.command(T.TEAM_SET_INFO, set, 0, CAPTAIN_FIELD, hdl)
  if hasc == true and captain == true then flags = flags + CAPTAIN_FLAG end
  local number = 0
  local oks, slot = VRFW.host.command(T.TEAM_CHARA_INDEX, set, 0, hdl)
  if oks == true and type(slot) == "number" then
    local okn, n = VRFW.host.command(T.SHIRT_NUMBER, set, 0, slot, NUMBER_ITEM)
    if okn == true and type(n) == "number" then number = n end
  end
  return {uniform = uniform, number = number, flags = flags}
end

-- Holds the cast in the one-model menu (hidden), every model at once: the performer on the carrier layer, the rest
-- (partners, opponents, the models the event loads by name) on the instances of the cast layer. `holds` rows are
-- {name, model, skip, kit}; each row set gets `ready` (1 built, 2 gave up or no instance left, nil no answer).
function BasicQOL.tech_preview.carrier(holds)
  local T, c = BasicQOL.tech_preview, BasicQOL.tech_preview.read_config()
  T.st.carrier_opened = false
  if not Has(c.carrier) then
    funcLuaCommand(T.OPEN_MENU, c.carrier)
    T.st.carrier_opened = true
  end
  Wait(240, function()
    local loading = VRFW.host.command(T.MENU_OPENING, c.carrier)
    return Has(c.carrier) and not (loading == true)
  end)
  coroutine.yield()
  T.st.carrier_set = true
  for i, h in ipairs(holds) do
    h.layer, h.inst, h.open = c.carrier_layer, 0, 0
    if i > 1 then h.layer, h.inst, h.open = c.cast_layer, i - 2, 1 end
    h.key = i == 1 and T.READY_KEY or CALC_CRC("basicqol_tp_model_ready_" .. (i - 1))
    VRFW.param.clear(h.key)
    if not h.skip then
      -- the kit as one argument: the cross-call drops a call with more than 8 arguments after menu and name. The
      -- uniform id goes as unsigned decimal text: the game's string.format("%d") refuses numbers from 2^31 up (its C
      -- long is 32 bits; owner log 2026-12-08: «bad argument #2 to 'format'», every play failed before any model)
      local kit = h.kit and string.format("%s %d %d", VRFW.ids.decimal_text(h.kit.uniform), h.kit.number, h.kit.flags)
        or ""
      local set = VRFW.host.command(T.CROSS, c.carrier, "BasicQOL.tp_carrier.carrier", "set", h.layer, h.model, h.inst,
        h.open, h.key, kit)
      if set ~= true then T.log("carrier: set of", h.name, "not run by the carrier menu:", tostring(set)) end
      T.st.cast[#T.st.cast + 1] = h
    end
  end
  local frames = 0
  Wait(c.model_wait or 300, function()
    frames = frames + 1
    local left = 0
    for _, h in ipairs(holds) do
      if h.ready == nil and not h.skip then
        if VRFW.param.has(h.key) then
          h.ready = VRFW.param.get(h.key)
        else
          VRFW.host.command(T.CROSS, c.carrier, "BasicQOL.tp_carrier.carrier", "poll", h.layer, h.key, h.inst)
          if VRFW.param.has(h.key) then h.ready = VRFW.param.get(h.key) else left = left + 1 end
        end
      end
    end
    return left == 0
  end)
  -- TEMP (techpreview4): every held model and its answer
  for _, h in ipairs(holds) do
    VRFW.param.clear(h.key)
    T.log("TEMP cast", h.name, "model", T.hex(h.model), "layer", T.hex(h.layer), "instance", h.inst, "ready",
      tostring(h.ready), "kit", h.kit and (T.hex(h.kit.uniform) .. " flags " .. h.kit.flags) or "none")
  end
  T.log("carrier", "menu opened", tostring(T.st.carrier_opened), "models", #T.st.cast, "frames", frames)
end

-- The cast of the preview: the seats and by-name models the event wants (CMND_VRFW_ANIM_PREVIEW_CAST), filled by the
-- script (CMND_BASICQOL_TECH_PREVIEW_CAST), held, and given as the CMND_VRFW_ANIM_PREVIEW arguments 3-5 (partners,
-- opponents as `model:body,…`; the held models `model,…`, the ones the event binds).
function BasicQOL.tech_preview.cast(skill, p)
  local T = BasicQOL.tech_preview
  local players, opponents, named = VRFW.host.command(T.PREVIEW_CAST, p.event)
  local cast = nil
  if type(players) == "number" then
    cast = VRFW.host.command(T.CAST, skill, p.hdl, players, opponents or 0, named or "")
  end
  if type(cast) ~= "table" then cast = {partners = {}, opponents = {}, named = {}} end
  local holds, by_name = {}, {}
  local perf = ModelOf(p.hdl)
  -- every player wears the active squad's kit for his role (owner 2026-12-07); the by-name models (ball, keshins) none
  -- row 1 is the performer's carrier layer, also when it has no model (`skip`: not set, not bound)
  holds[1] = {name = p.name, model = perf or 0, skip = perf == nil, kit = KitOf(cast.set, p.hdl, cast.keeper == true)}
  if perf == nil then T.log("carrier: no model id for", T.hex(p.hdl)) end
  local function add(name, model, kit)
    if type(name) == "string" and name ~= "" and type(model) == "number" and model ~= 0 and not by_name[name] then
      by_name[name] = true
      holds[#holds + 1] = {name = name, model = model, kit = kit}
    end
  end
  by_name[p.name or ""] = true
  for _, m in ipairs(cast.partners or {}) do add(m.name, ModelOf(m.hdl), KitOf(cast.set, m.hdl, m.keeper == true)) end
  for _, m in ipairs(cast.opponents or {}) do add(m.name, ModelOf(m.hdl), KitOf(cast.set, m.hdl, m.keeper == true)) end
  for _, n in ipairs(cast.named or {}) do add(n, CALC_CRC(n)) end
  T.carrier(holds)
  -- the performer is bound as soon as it was set (as before the cast); the rest only when built
  local held = {}
  for i, h in ipairs(holds) do
    if not h.skip and (i == 1 or h.ready == 1) then held[#held + 1] = h.name end
  end
  local function csv(list)
    local t = {}
    for _, m in ipairs(list or {}) do t[#t + 1] = tostring(m.name) .. ":" .. tostring(m.body or 1) end
    return table.concat(t, ",")
  end
  return csv(cast.partners), csv(cast.opponents), table.concat(held, ",")
end

-- layer crcs as the comma list BasicQOL.tp_carrier.bars takes
local function LayerList(layers)
  local t = {}
  for _, l in ipairs(layers or {}) do t[#t + 1] = tostring(math.floor(l)) end
  return table.concat(t, ",")
end

-- everything the play changed, given back in reverse (also after an error)
function BasicQOL.tech_preview.restore(why)
  local T, st, c = BasicQOL.tech_preview, BasicQOL.tech_preview.st, BasicQOL.tech_preview.read_config()
  if st == nil then
    T.busy = false
    return
  end
  T.st = nil
  if st.running then VRFW.host.command(T.LIVE_CTL, "release", 0) end
  VRFW.host.command(T.FADE, 1, 0)
  if st.list then BasicQOL.tp_carrier.bars(0, "") end
  for i = #(st.bars or {}), 1, -1 do
    VRFW.host.command(T.CROSS, st.bars[i], "BasicQOL.tp_carrier.bars", 0, "")
  end
  for i = #(st.hidden or {}), 1, -1 do
    VRFW.host.menu_command(T.SHOW, st.hidden[i])
    VRFW.host.menu_command(T.RESUME, st.hidden[i])
  end
  if st.carrier_set and c ~= nil then
    for i = #(st.cast or {}), 1, -1 do
      local h = st.cast[i]
      VRFW.host.command(T.CROSS, c.carrier, "BasicQOL.tp_carrier.carrier", "end", h.layer, 0, h.inst, h.open)
    end
    if st.carrier_opened then VRFW.host.command(T.CLOSE_MENU, c.carrier) end
  end
  if type(VRFW.top_bar.hide) == "function" then pcall(VRFW.top_bar.hide, false) end
  if st.bgm then VRFW.host.command(T.BGM_RESUME) end
  VRFW.host.command(T.FADE, 0, c and c.fade_s or 0.3)
  T.busy = false
  T.log("back to the list:", why, "menus", #(st.hidden or {}), "bars", #(st.bars or {}))
  T.log("TEMP list at restore:", T.list_place(), "saved:", tostring(st.list_place))
  T.trace = 12
end

-- The back key (pad B / Back, keyboard Esc / Backspace) while the cut-in plays: read from the devices (VRFW.grid's raw
-- reader), since the list's menus are stopped and their menu input answers nothing (owner 2026-12-08: Esc never ended
-- it); asked only when the input news moved. `r` = { keys, news, down }; true on a press made during the play (a key
-- already down at the first read is no press).
local function BackPressed(r)
  local news = VRFW.input_news.version()
  if news == r.news then return false end
  r.news = news
  r.keys:tick()
  local down = r.keys:down("back")
  local press = down and r.down == false
  r.down = down
  return press
end

-- the coroutine of one preview (resumed by Step)
function BasicQOL.tech_preview.play(skill)
  local T, c = BasicQOL.tech_preview, BasicQOL.tech_preview.read_config()
  local p = T.plan(skill)
  if c == nil or p == nil or not p.ok then return end
  local ctx = T.context()
  if ctx ~= "" then
    T.log("not played:", ctx)
    return
  end
  T.busy = true
  T.st = {hidden = {}, bars = {}, cast = {}, list_place = T.list_place()}
  T.trace = 0
  T.log("TEMP list saved:", T.st.list_place)
  T.log("play", T.hex(skill), p.event, "by", p.name, T.hex(p.hdl), "body", p.body,
    "category", p.category, "(" .. tostring(p.how) .. ")")
  if type(VRFW.top_bar.hide) == "function" then pcall(VRFW.top_bar.hide, true) end
  funcLuaCommand(T.BGM_STOP, c.bgm_fade_s or 0.5)
  T.st.bgm = true
  funcLuaCommand(T.FADE, 1, c.fade_s or 0.3)
  FadeWait()
  -- Holds the cast under the black.
  local partners, opponents, held = T.cast(skill, p)
  local slot, notes = VRFW.host.command(T.PREVIEW, p.event, p.name, p.body, partners, opponents, held)
  T.log("preview slot", tostring(slot), tostring(notes))
  if slot == nil or type(slot) ~= "string" or slot == "" then
    T.restore("no preview slot")
    return
  end
  for _, m in ipairs(c.hide or {}) do
    if Has(m) then
      VRFW.host.menu_command(T.SUSPEND, m)
      VRFW.host.menu_command(T.HIDE, 1, m)
      T.st.hidden[#T.st.hidden + 1] = m
    end
  end
  local bars = LayerList(c.bar_layers)
  -- the list's parent menu too (its header and guides, if shown)
  local menus = {}
  for _, m in ipairs(c.bar_menus or {}) do menus[#menus + 1] = m end
  local okp, parent = pcall(function() return MENU_DEF.GetParentMenuID() end)
  if okp and type(parent) == "number" and parent ~= 0 then menus[#menus + 1] = parent end
  local done = {}
  for _, m in ipairs(menus) do
    if not done[m] and Has(m) then
      done[m] = true
      VRFW.host.command(T.CROSS, m, "BasicQOL.tp_carrier.bars", 1, bars)
      T.st.bars[#T.st.bars + 1] = m
    end
  end
  -- this screen's layers the whole-menu hide leaves drawn (the move card, its own button guide and page guide, and the
  -- overlays the mods declare with VRFW.paint.overlay): every shown instance hidden here, shown again at the restore
  local list = LayerList(c.list_layers)
  local overlays = LayerList(VRFW.paint.overlays())
  if overlays ~= "" then list = list == "" and overlays or (list .. "," .. overlays) end
  T.st.list = BasicQOL.tp_carrier.bars(1, list) == true
  -- TEMP (techpreview3): which menus and list layers the play hid
  local hid = {}
  for _, m in ipairs(T.st.hidden) do hid[#hid + 1] = T.hex(m) end
  local bm = {}
  for _, m in ipairs(T.st.bars) do bm[#bm + 1] = T.hex(m) end
  T.log("TEMP hidden menus", table.concat(hid, ","), "list layers hidden", #(BasicQOL.tp_carrier.hidden_bars or {}),
    "bar menus", table.concat(bm, ","), "parent", okp and T.hex(parent or 0) or tostring(parent))
  if (c.backdrop or 0) ~= 0 then VRFW.host.command(T.CRAFT, c.backdrop) end
  local res, nowait = VRFW.host.command(T.RESERVE, CALC_CRC(slot))
  local note = ""
  if res == nil then
    note = "CMND_RESERVE_EVENT raised: " .. tostring(res)
  elseif type(res) ~= "number" then
    note = "CMND_RESERVE_EVENT answered " .. tostring(res)
  end
  VRFW.host.command(T.LIVE_WINDOW, 0, 0, 0, 0, 0)
  VRFW.host.command(T.LIVE_VIEW, 1, 0, 0)
  local run, why = VRFW.host.command(T.LIVE_RUN, type(res) == "number" and res or 0, slot, note)
  if run ~= true and why == nil then
    -- the framework's run always names its reason: no answer at all is a command no handler took
    why = "CMND_VRFW_ANIM_LIVE_RUN gave no answer (no framework handler registered it)"
  end
  T.log("run", slot, "reserved", tostring(res), tostring(nowait), "->", tostring(run), tostring(why),
    "model held", tostring(held), "menus hidden", #T.st.hidden)
  if not (run == true) then
    T.restore("not played: " .. tostring(why))
    return
  end
  T.st.running = true
  VRFW.host.command(T.LIVE_CTL, "hold", 0)      -- played into its end, then the scene closes
  local frames, phase, faded, ended, seen = 0, "starting", false, false, {}
  local back = {keys = VRFW.grid.keys({pad = true})}
  while frames < (c.max_frames or 7200) do
    coroutine.yield()
    frames = frames + 1
    local ph = VRFW.host.command(T.LIVE_TICK)
    phase = type(ph) == "string" and ph or "error"
    if not seen[phase] then
      seen[phase] = true
      T.log("phase", phase, "frame", frames)
    end
    if phase == "running" and not faded then
      faded = true
      funcLuaCommand(T.FADE, 0, c.fade_s or 0.3)
    end
    if phase ~= "starting" and phase ~= "running" then break end
    -- the framework ends a still starting event as soon as its timeline plays; the scene then closes as after a full play
    if not ended and c.back_skips == 1 and BackPressed(back) then
      ended = true
      VRFW.host.command(T.LIVE_CTL, "end", 0)
      T.log("ended with back at frame", frames, "phase", phase)
    end
  end
  -- the list comes back only once the back key is up: its own back row must not take the press that ended the cut-in
  if ended then
    Wait(c.max_frames or 7200, function()
      BackPressed(back)
      return not back.down
    end)
  end
  if phase == "starting" or phase == "running" then
    T.log("timeout after", frames, "frames: ended")
    VRFW.host.command(T.LIVE_CTL, "end", 0)
    Wait(600, function()
      local ph = VRFW.host.command(T.LIVE_TICK)
      return not ((ph == "starting" or ph == "running"))
    end)
  end
  local played = "played (" .. phase .. ", " .. frames .. " frames)"
  T.restore(played)
  FadeWait()
end

local OWNER = "BasicQOL.tech_preview"

-- the focused move, set before the game fills the card (the guide the focus change sets reads it)
VRFW.host.wrap_once("UpdateSkillDetailWindow", OWNER, function(prev, a1, ...)
  local s = type(a1) == "number" and a1 or 0
  if s ~= BasicQOL.tech_preview.skill then BasicQOL.tech_preview.skill = s end
  local r = table.pack(prev(a1, ...))
  BasicQOL.tech_preview.trace_list("UpdateSkillDetailWindow", a1)
  return table.unpack(r, 1, r.n)
end)

-- the shop's focused row (retail UpdateSelectItemInfo(row, item, category, …)): its item's move, 0 for an item that is
-- no move; set before the game fills the card, like UpdateSkillDetailWindow
VRFW.host.wrap_once("UpdateSelectItemInfo", OWNER, function(prev, row, item, ...)
  local s = type(item) == "number" and VRFW.host.command(BasicQOL.tech_preview.ITEM_TO_SKILL, item) or 0
  BasicQOL.tech_preview.skill = type(s) == "number" and s or 0
  return prev(row, item, ...)
end)

-- a tab whose list is empty leaves no move on the card
VRFW.host.wrap_once("OnChangeFocus", OWNER, function(prev, a1, a2)
  local r = table.pack(prev(a1, a2))
  if a1 == BasicQOL.tech_preview.TAB then
    local n = VRFW.host.menu_command(BasicQOL.tech_preview.LIST_COUNT, BasicQOL.tech_preview.LIST)
    if type(n) == "number" and n <= 0 then BasicQOL.tech_preview.skill = 0 end
  end
  BasicQOL.tech_preview.trace_list("OnChangeFocus", a1, a2)
  return table.unpack(r, 1, r.n)
end)

-- TEMP (techpreview list position): the tab's list fill (retail OnChangeFocus of the tab bar), logged after a restore
if type(LISTVIEW) == "table" and type(LISTVIEW.SetupTabText) == "function" and not BasicQOL.tech_preview.fill_traced then
  BasicQOL.tech_preview.fill_traced = true
  local fill = LISTVIEW.SetupTabText
  LISTVIEW.SetupTabText = function(...)
    local r = table.pack(fill(...))
    BasicQOL.tech_preview.trace_list("SetupTabText")
    return table.unpack(r, 1, r.n)
  end
end

VRFW.host.hook_command(BasicQOL.tech_preview.LVIS, function(nxt, id, layer, ...)
  BasicQOL.tech_preview.card_changed(layer)
  return nxt(id, layer, ...)
end, OWNER, {menu = true})

for _, point in ipairs({"OnOpenLayer", "OnCloseLayer"}) do
  VRFW.host.wrap_once(point, OWNER, function(prev, a1, ...)
    BasicQOL.tech_preview.card_changed(a1)
    return prev(a1, ...)
  end, {create = true})
end

VRFW.host.wrap_once("OnSetupLayer", OWNER, function(prev, a1, a2)
  BasicQOL.tech_preview.card_changed(a1)
  return prev(a1, a2)
end, {create = true})

-- the preview key's function (its input rows on the list's layers, tech_preview.toml): taken here, the screen never
-- sees it; nothing reaches the screen while a preview plays
VRFW.host.wrap_once("OnFunction", OWNER, function(prev, a1, ...)
  if BasicQOL.tech_preview.busy then return end
  if a1 == BasicQOL.tech_preview.FUNCTION then
    BasicQOL.tech_preview.request()
    return 1
  end
  return prev(a1, ...)
end, {create = true})

-- frame-calls: idle frames call nothing (the key is an input row, its press a function); the card state comes from
-- VRFW.host.layers, the move is asked only on a press.
VRFW.host.wrap_once("Step", OWNER, function(prev, ...)
  local r
  if BasicQOL.tech_preview.busy and BasicQOL.tech_preview.co == nil then
    BasicQOL.tech_preview.restore("left busy")
  end
  if not BasicQOL.tech_preview.busy then r = table.pack(prev(...)) end
  local ok, e = pcall(BasicQOL.tech_preview.step)
  if not ok then BasicQOL.tech_preview.log("step error:", e) end
  if r ~= nil then return table.unpack(r, 1, r.n) end
end, {create = true})

-- R3 «Preview» in the screen's button guide (VRFW.footer_prompts), shown while a press would play: the guide is set
-- by the screen on focus changes, after UpdateSkillDetailWindow gave the move. The glyph is the text row that holds
-- the key tag <CMD_BASICQOL_TECH_PREVIEW> (pad R3 / keyboard P, as the player bound it).
if VRFW.footer_prompts ~= nil then
  local stem = VRFW.host.stem()
  VRFW.footer_prompts.add({
    name = "BasicQOL.TechPreview",
    menu = stem,
    text = BasicQOL.tech_preview.GUIDE_TEXT,
    icon = BasicQOL.tech_preview.GUIDE_GLYPH,
    command = BasicQOL.tech_preview.KEY,
    order = 200,
    -- what it does, for a screen that draws this key elsewhere (VRFW.footer_prompts.shown_role)
    role = "technique_preview",
    when = function()
      return BasicQOL.tech_preview.want()
    end,
  })
  VRFW.footer_prompts.attach(stem, "UpdateButtonGuide", BasicQOL.tech_preview.GUIDES)
end
