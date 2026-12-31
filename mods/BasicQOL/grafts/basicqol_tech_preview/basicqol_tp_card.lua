-- The focused special move of a list and its preview key; BasicQOL.event_preview plays the cut-in.
BasicQOL = BasicQOL or {}
BasicQOL.tech_preview = {
  CMD = @crc:CMND_BASICQOL_TECH_PREVIEW@, CAST = @crc:CMND_BASICQOL_TECH_PREVIEW_CAST@,
  KEY = @crc:CMD_BASICQOL_TECH_PREVIEW@, FUNCTION = @crc:BasicQOL.TechPreview.Play@,
  ACTION = "BasicQOL.TechPreview.Play",  -- its input action (focus = "row": VRFW.focus.acts)
  LVIS = @crc:CMND_SET_LAYER_VISIBLE@,
  LIST_COUNT = VRFW.commands.LIST_COUNT, ITEM_TO_SKILL = VRFW.commands.ITEM_TO_SKILL,
  GUIDE_TEXT = @crc:basicqol_tech_preview@, GUIDE_GLYPH = @crc:basicqol_tech_preview_key@,
  CARD = @crc:team02_02_skill_detail_info@,
  LIST = @crc:team05_03_ability_list@, TAB = @crc:cmn06_20_list_tab_item@,
  -- the button guides the preview's entry joins: the list screens' and the shop's (the shop's technique search names
  -- the same two: one attach per screen takes them all)
  GUIDES = {@crc:mainmenu01_06_base_button_guide@, @crc:shopmenu01_06_base_button_guide@},
  skill = 0, plans = {},
}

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
  if BasicQOL.event_preview.busy or T.skill == 0 then return false end
  if not VRFW.focus.acts(T.ACTION) then return false end
  if not T.card_up() then return false end
  if T.ctx_skill ~= T.skill then
    T.ctx_skill, T.ctx = T.skill, BasicQOL.event_preview.context(BasicQOL.event_preview.config())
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
VRFW.focus.take(BasicQOL.tech_preview.ACTION, BasicQOL.tech_preview.request)

-- Plays move `skill` with the squad players the script picks.
function BasicQOL.tech_preview.play(skill)
  local T = BasicQOL.tech_preview
  local p = T.plan(skill)
  if p == nil or not p.ok then return end
  BasicQOL.event_preview.start({
    config = BasicQOL.event_preview.config(), event = p.event, hdl = p.hdl, name = p.name, body = p.body,
    note = BasicQOL.event_preview.hex(skill) .. " category " .. tostring(p.category) .. " (" .. tostring(p.how) .. ")",
    cast = function(players, opponents)
      return VRFW.host.command(T.CAST, skill, p.hdl, players, opponents)
    end,
    list = {tabs = T.TAB, rows = BasicQOL.shop_list ~= nil and BasicQOL.shop_list.LIST or T.LIST},
  })
end

local OWNER = "BasicQOL.tech_preview"

-- the focused move, set before the game fills the card (the guide the focus change sets reads it)
VRFW.host.wrap_once("UpdateSkillDetailWindow", OWNER, function(prev, a1, ...)
  local s = type(a1) == "number" and a1 or 0
  if s ~= BasicQOL.tech_preview.skill then BasicQOL.tech_preview.skill = s end
  local r = table.pack(prev(a1, ...))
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
  return table.unpack(r, 1, r.n)
end)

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
-- sees it; nothing reaches the screen while a preview plays. Over a row a mod shows as a model the press goes to the
-- model's action on the same button (VRFW.focus.press)
VRFW.host.wrap_once("OnFunction", OWNER, function(prev, a1, ...)
  if BasicQOL.event_preview.busy then return end
  if a1 == BasicQOL.tech_preview.FUNCTION then
    VRFW.focus.press(BasicQOL.tech_preview.ACTION)
    return 1
  end
  return prev(a1, ...)
end, {create = true})

-- frame-calls: idle frames call nothing (the key is an input row, its press a function); the card state comes from
-- VRFW.host.layers, the move is asked only on a press.
VRFW.host.wrap_once("Step", OWNER, function(prev, ...)
  local T = BasicQOL.tech_preview
  local r = table.pack(BasicQOL.event_preview.frame(prev, ...))
  if T.requested == true then
    T.requested = false
    if T.want() then T.play(T.skill) end
  end
  return table.unpack(r, 1, r.n)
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
