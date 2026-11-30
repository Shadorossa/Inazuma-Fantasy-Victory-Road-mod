-- live player (CMND_VRFW_ANIM_PREVIEW / CMND_VRFW_ANIM_LIVE_*), the performer held by chara_model_only_view_menu
BasicQOL = BasicQOL or {}
BasicQOL.tech_preview = {
  CMD = @crc:CMND_BASICQOL_TECH_PREVIEW@, CFG_CMD = @crc:CMND_BASICQOL_TECH_PREVIEW_CFG@,
  PREVIEW = @crc:CMND_VRFW_ANIM_PREVIEW@, RESERVE = @crc:CMND_RESERVE_EVENT@,
  LIVE_RUN = @crc:CMND_VRFW_ANIM_LIVE_RUN@, LIVE_TICK = @crc:CMND_VRFW_ANIM_LIVE_TICK@,
  LIVE_CTL = @crc:CMND_VRFW_ANIM_LIVE_CTL@, LIVE_WINDOW = @crc:CMND_VRFW_ANIM_LIVE_WINDOW@,
  LIVE_VIEW = @crc:CMND_VRFW_ANIM_LIVE_VIEW@,
  INPUT = @crc:CMND_CHECK_INPUT_CMD@, MENU_CTRL = @crc:MENU_CTRL@, KEY = @crc:CMD_BASICQOL_TECH_PREVIEW@,
  CANCEL = @crc:CMD_CANCEL@, FOCUS_ACTIVE = @crc:CMND_IS_CTRL_FOCUS_ACTIVE@,
  EXIST_MENU = @crc:CMND_IS_EXIST_MENU_OBJECT@, LAYER_NUM = @crc:CMND_GET_CREATE_LAYER_NUM@, IS_OPEN = @crc:CMND_IS_OPEN_LAYER@, OPEN = @crc:CMND_OPEN_LAYER@,
  LVIS = @crc:CMND_SET_LAYER_VISIBLE@, IS_LVIS = @crc:CMND_IS_LAYER_VISIBLE@, POS = @crc:CMND_SET_LAYER_LOCAL_POS@, SET_STR = @crc:CMND_SET_MENU_TEXT_STRING@, PLATE = @crc:CMND_UPDATE_TEXT_PLATE@,
  TEXT_GET = @crc:CMND_TEXT_GET@, LIST_COUNT = 2389020234, ITEM_TO_SKILL = 901208644,
  SUSPEND = 369172623, RESUME = 66378409, HIDE = 1670867360, SHOW = 3257327861, CROSS = VRFW.commands.CROSS_CALL,
  OPEN_MENU = @crc:CMND_OPEN_MENU_OBJECT@, CLOSE_MENU = @crc:CMND_CLOSE_MENU_OBJECT@, MENU_LOADING = 667479479,
  BGM_STOP = @crc:CMND_BGM_STOP@, BGM_RESUME = @crc:CMND_BGM_RESUME@, FADE = 609722083, IS_FADE = @crc:CMND_BRIGHT_IS_FADE@, CRAFT = @crc:CMND_EXEC_CRAFT_OBJ_ID@,
  CHARA_INFO = VRFW.commands.CHARA_STATUS, CHARA_MODEL_ID = 347353059,
  HINT = @crc:basicqol_tp_hint@, N_BTN = @crc:_text_btn01@, N_GUIDE = @crc:_text_guide01@,
  TXT_KEY = @crc:basicqol_tech_preview_key@, TXT_WORD = @crc:basicqol_tech_preview@,
  CARD = @crc:team02_02_skill_detail_info@, ITEM = @crc:team08_02_ability_list_item@,
  LIST = @crc:team05_03_ability_list@, TAB = @crc:cmn06_20_list_tab_item@,
  READY_KEY = @crc:basicqol_tp_model_ready@,
  skill = 0, plans = {}, shown = nil, opened = false, texts = false, busy = false, co = nil, cfg = nil,
}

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

function BasicQOL.tech_preview.hint_ready()
  local T = BasicQOL.tech_preview
  -- The prompt layer's state from the menu's kept layer answers (asked again only after a layer change).
  if VRFW.host.layers.count(T.HINT) <= 0 then return false end
  if not VRFW.host.layers.open(T.HINT, 0) then
    if not T.opened then
      T.opened = true
      T.open_wait = 0
      VRFW.host.menu_command(T.OPEN, T.HINT, 0)
      T.log("prompt layer opened")
    end
    T.open_wait = (T.open_wait or 0) + 1
    if T.open_wait < 30 then return false end
  end
  if not T.texts then
    T.texts = true
    local key = funcLuaCommand(T.TEXT_GET, T.TXT_KEY)
    local word = funcLuaCommand(T.TEXT_GET, T.TXT_WORD)
    if type(key) ~= "string" or key == "" then key = "<CMD_BASICQOL_TECH_PREVIEW>" end
    if type(word) ~= "string" then word = "" end
    VRFW.host.menu_command(T.SET_STR, T.HINT, T.N_BTN, key, 0)
    VRFW.host.menu_command(T.SET_STR, T.HINT, T.N_GUIDE, word, 0)
    VRFW.host.menu_command(T.PLATE, T.HINT, 0, T.N_GUIDE)
    -- Places the prompt.
    local pager = (type(VRFW.pager) == "table" and type(VRFW.pager.pill_register) == "function") and VRFW.pager or nil
    function T.place_pill(dx, dy)
      local c = T.read_config()
      local x, y = (c and c.hint_x or 0) + (dx or 0), (c and c.hint_y or 0) + (dy or 0)
      VRFW.host.menu_command(T.POS, T.HINT, x, y, 0, 0)
    end
    if pager ~= nil then
      pager.pill_register("tech_preview", 2, T.place_pill)
      T.place_pill(pager.pill_offset("tech_preview"))
    else
      T.place_pill(0, 0)
    end
    local c = T.read_config()
    T.log("prompt ready", "offset", c and c.hint_x or 0, c and c.hint_y or 0)
  end
  return true
end

function BasicQOL.tech_preview.show(on)
  if BasicQOL.tech_preview.shown == on then return end
  BasicQOL.tech_preview.shown = on
  VRFW.host.menu_command(BasicQOL.tech_preview.LVIS, BasicQOL.tech_preview.HINT, 0, on)
  if type(VRFW.pager) == "table" and type(VRFW.pager.pill_show) == "function" then
    pcall(VRFW.pager.pill_show, "tech_preview", on)
  end
end

-- the prompt shows for a special move with a cut-in while the card is up, over the menu-scene dock
function BasicQOL.tech_preview.want()
  local T = BasicQOL.tech_preview
  if T.busy or T.skill == 0 then return false end
  if not VRFW.host.layers.shown(T.CARD, 0) then return false end
  if T.ctx_skill ~= T.skill then
    T.ctx_skill, T.ctx = T.skill, T.context()
  end
  if T.ctx ~= "" then return false end
  local p = T.plan(T.skill)
  return p ~= nil and p.ok
end

-- A press of the preview from another script (BasicQOL's thumbnail click): played on the next Step under the same
-- rules as the key (prompt wanted, move list focused).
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
  local asked = T.requested == true
  T.requested = false
  if not T.hint_ready() then return end
  local want = T.want()
  T.show(want)
  if not want then return end
  -- The key first: an idle frame asks the game only for it, the list focus only on a press.
  local pressed = asked or VRFW.host.command(T.INPUT, T.MENU_CTRL, T.KEY) == true
  if not pressed then return end
  local act = VRFW.host.menu_command(T.FOCUS_ACTIVE, T.ITEM)
  if not (act == true) then return end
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

-- Returns the performer's model held by the one-model menu (hidden).
function BasicQOL.tech_preview.carrier(hdl)
  local T, c = BasicQOL.tech_preview, BasicQOL.tech_preview.read_config()
  local base = VRFW.host.command(T.CHARA_INFO, hdl, 4)
  local model = VRFW.host.command(T.CHARA_MODEL_ID, base or 0)
  if model == nil or type(model) ~= "number" or model == 0 then
    T.log("carrier: no model id for", T.hex(hdl), tostring(base), tostring(model))
    return false
  end
  T.st.carrier_opened = false
  if not Has(c.carrier) then
    funcLuaCommand(T.OPEN_MENU, c.carrier)
    T.st.carrier_opened = true
  end
  Wait(240, function()
    local loading = VRFW.host.command(T.MENU_LOADING, c.carrier)
    return Has(c.carrier) and not (loading == true)
  end)
  coroutine.yield()
  VRFW.param.clear(T.READY_KEY)
  VRFW.host.command(T.CROSS, c.carrier, "BasicQOL.tp_carrier.carrier", "set", c.carrier_layer, model)
  local ready, frames = nil, 0
  Wait(c.model_wait or 300, function()
    frames = frames + 1
    VRFW.host.command(T.CROSS, c.carrier, "BasicQOL.tp_carrier.carrier", "poll", c.carrier_layer, T.READY_KEY)
    if VRFW.param.has(T.READY_KEY) then
      ready = VRFW.param.get(T.READY_KEY)
      return true
    end
    return false
  end)
  VRFW.param.clear(T.READY_KEY)
  T.log("carrier", "menu opened", tostring(T.st.carrier_opened), "model", T.hex(model), "base", T.hex(base), "ready",
    tostring(ready), "frames", frames)
  return ready == 1
end

local function BarList()
  local c, t = BasicQOL.tech_preview.read_config(), {}
  for _, l in ipairs(c.bar_layers or {}) do t[#t + 1] = tostring(math.floor(l)) end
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
  for i = #(st.bars or {}), 1, -1 do
    VRFW.host.command(T.CROSS, st.bars[i], "BasicQOL.tp_carrier.bars", 0, "")
  end
  for i = #(st.hidden or {}), 1, -1 do
    VRFW.host.menu_command(T.SHOW, st.hidden[i])
    VRFW.host.menu_command(T.RESUME, st.hidden[i])
  end
  if st.carrier_set and c ~= nil then
    VRFW.host.command(T.CROSS, c.carrier, "BasicQOL.tp_carrier.carrier", "end", c.carrier_layer)
    if st.carrier_opened then VRFW.host.command(T.CLOSE_MENU, c.carrier) end
  end
  if type(VRFW.top_bar.hide) == "function" then pcall(VRFW.top_bar.hide, false) end
  if st.bgm then VRFW.host.command(T.BGM_RESUME) end
  VRFW.host.command(T.FADE, 0, c and c.fade_s or 0.3)
  T.busy = false
  T.show(false)
  T.log("back to the list:", why, "menus", #(st.hidden or {}), "bars", #(st.bars or {}))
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
  T.st = {hidden = {}, bars = {}}
  T.show(false)
  T.log("play", T.hex(skill), p.event, "by", p.name, T.hex(p.hdl), "body", p.body,
    "category", p.category, "(" .. tostring(p.how) .. ")")
  if type(VRFW.top_bar.hide) == "function" then pcall(VRFW.top_bar.hide, true) end
  funcLuaCommand(T.BGM_STOP, c.bgm_fade_s or 0.5)
  T.st.bgm = true
  funcLuaCommand(T.FADE, 1, c.fade_s or 0.3)
  FadeWait()
  -- Holds the carrier under the black.
  T.st.carrier_set = true
  local held = T.carrier(p.hdl)
  local slot, notes = VRFW.host.command(T.PREVIEW, p.event, p.name, p.body)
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
  local bars = BarList()
  for _, m in ipairs(c.bar_menus or {}) do
    if Has(m) then
      VRFW.host.command(T.CROSS, m, "BasicQOL.tp_carrier.bars", 1, bars)
      T.st.bars[#T.st.bars + 1] = m
    end
  end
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
  T.log("run", slot, "reserved", tostring(res), tostring(nowait), "->", tostring(run), tostring(why),
    "model held", tostring(held), "menus hidden", #T.st.hidden)
  if not (run == true) then
    T.restore("not played: " .. tostring(why))
    return
  end
  T.st.running = true
  VRFW.host.command(T.LIVE_CTL, "hold", 0)      -- played into its end, then the scene closes
  local frames, phase, faded, ended, seen = 0, "starting", false, false, {}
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
    if not ended and c.back_skips == 1 and phase == "running" then
      local back = VRFW.host.command(T.INPUT, T.MENU_CTRL, T.CANCEL)
      if back == true then
        ended = true
        VRFW.host.command(T.LIVE_CTL, "end", 0)
        T.log("ended with B at frame", frames)
      end
    end
  end
  if phase == "starting" or phase == "running" then
    T.log("timeout after", frames, "frames: ended")
    VRFW.host.command(T.LIVE_CTL, "end", 0)
    Wait(600, function()
      local ph = VRFW.host.command(T.LIVE_TICK)
      return not ((ph == "starting" or ph == "running"))
    end)
  end
  T.restore("played (" .. phase .. ", " .. frames .. " frames)")
  FadeWait()
end

local OWNER = "BasicQOL.tech_preview"

VRFW.host.wrap_once("UpdateSkillDetailWindow", OWNER, function(prev, a1, ...)
  local r = table.pack(prev(a1, ...))
  local s = type(a1) == "number" and a1 or 0
  if s ~= BasicQOL.tech_preview.skill then BasicQOL.tech_preview.skill = s end
  return table.unpack(r, 1, r.n)
end)

-- a tab whose list is empty leaves no move on the card
VRFW.host.wrap_once("OnChangeFocus", OWNER, function(prev, a1, a2)
  local r = table.pack(prev(a1, a2))
  if a1 == BasicQOL.tech_preview.TAB then
    local n = VRFW.host.menu_command(BasicQOL.tech_preview.LIST_COUNT, BasicQOL.tech_preview.LIST)
    if type(n) == "number" and n <= 0 then BasicQOL.tech_preview.skill = 0 end
  end
  return table.unpack(r, 1, r.n)
end)

VRFW.host.wrap_once("OnSetupLayer", OWNER, function(prev, a1, a2)
  if a1 == BasicQOL.tech_preview.HINT then
    VRFW.host.menu_command(BasicQOL.tech_preview.LVIS, a1, a2, false)
    BasicQOL.tech_preview.shown = false
  end
  return prev(a1, a2)
end, {create = true})

VRFW.host.wrap_once("OnFunction", OWNER, function(prev, ...)
  if BasicQOL.tech_preview.busy then return end
  return prev(...)
end, {create = true})

-- frame-calls: polls the preview key each Step (no engine input event yet; native input event follow-up); the prompt
-- and card states come from VRFW.host.layers, the list focus is asked only on a press.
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
