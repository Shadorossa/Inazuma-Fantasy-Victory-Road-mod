-- The Spirit page of the player page: one card for the player's Spirit (else his Mix) with its band, portrait, own move,
-- gauges and armour badge; L3 switches between the two halves. Declared by the Spirit part
-- (mods/VictoryRoadDeluxe/Techniques/Hypertechniques/Spirit/spirit_page), which delegates its page change and hide here.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.spirit_page = type(VictoryRoadDeluxe.spirit_page) == "table" and VictoryRoadDeluxe.spirit_page or {}
@SPIRIT_CARD@
;(function()
  local S = VictoryRoadDeluxe.spirit_page
  S.LAYOUT = @LAYOUT@
  local L = S.LAYOUT.layers
  S.C = {LIST_VISIBLE = 2171393651, TENSION_SCALE = 3413028567}   -- (list, on); (team info, global) -> the team's tension scale
  S.PRIM_TENSION, S.PRIM_POWER = 3424269865, 2223127589          -- the move window's tension and power number primitives
  S.NAME_STYLE_AURA = 11                                         -- SKILL_NAME style of an aura window's title
  S.SKILL_LAYER_POINT = 1803124851                               -- the move detail's attach point while no fill named one
  S.mix_view = S.mix_view == true                                -- L3 or the chosen form shows the Mix half
  S.on = false                                                   -- whether the page's attach rows are switched on now
  S.plate_type = 0                                               -- SetPersonalPlateType (the rpg locator set)
  S.shown_type = nil                                             -- the plate's page type
  S.pending = nil                                                -- {chara, left, settle}: a card drawn again next frames
  S.in_show = false

  local logger = nil
  function S.log(...)
    logger = logger or VRFW.logger.new("VictoryRoadDeluxe spirit page")
    logger(...)
  end

  -- The page's index and type, from the Spirit part's declaration (nil while the part is off).
  function S.page_type()
    local page = VictoryRoadDeluxe.SPIRIT_PAGE
    return type(page) == "table" and page.TYPE or nil
  end

  function S.exists(layer)
    return VRFW.host.layer_exists(layer)
  end

  -- Opens instance `inst` of `layer` once (a layer opened here is usable from the next frame).
  function S.open(layer, inst)
    if S.exists(layer) and VRFW.host.menu_command(@crc:CMND_IS_OPEN_LAYER@, layer, inst) ~= true then
      VRFW.host.menu_command(@crc:CMND_OPEN_LAYER@, layer, inst)
      S.opened = true
    end
  end

  function S.hide_instance(layer, inst)
    if S.exists(layer) and VRFW.host.layers.open(layer, inst) and VRFW.host.layers.shown(layer, inst) then
      VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, layer, inst, false)
    end
  end

  function S.mesh(layer, mesh, on)
    VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, layer, mesh, on, 0)
  end

  function S.locator(layer, node, on)
    VRFW.host.menu_command(VRFW.commands.NODE_VISIBLE, layer, node, on, 0)
  end

  function S.text_visible(layer, node, on)
    VRFW.host.menu_command(VRFW.commands.TEXT_VISIBLE, layer, node, on, 0)
  end

  -- The text of menu text id `id` ("" when it has none).
  function S.text(id)
    local s = VRFW.host.command(@crc:CMND_TEXT_GET@, id)
    return type(s) == "string" and s or ""
  end

  -- The team whose tension scale the gauges use (the match's), nil outside a match.
  function S.team_info()
    if type(GetSoccerTeamInfo) ~= "function" then
      return nil
    end
    local ok, found, team = pcall(GetSoccerTeamInfo, 0)
    if not ok or not found or team == nil or team == 255 then
      return nil
    end
    if not VRFW.host.command(S.C.TENSION_SCALE, team, true) then
      return nil
    end
    return team
  end

  -- The name of move `skill` (in name style `style`), nil when the game has none.
  function S.move_name(skill, style)
    local known, name_id = VRFW.host.command(@crc:CMND_GET_SOCCER_SKILL_INFO@, skill, 4)
    if not known or name_id == nil then
      return nil
    end
    if style ~= nil then
      return VRFW.host.command(VRFW.commands.SKILL_NAME, name_id, style)
    end
    return VRFW.host.command(VRFW.commands.SKILL_NAME, name_id)
  end

  -- «Name (kind)»: the aura kind of `skill` after its name.
  function S.with_kind(name, skill)
    local t = VictoryRoadDeluxe.spirit_card.aura_type(skill)
    local id = t ~= nil and S.LAYOUT.kind_texts[t] or nil
    local kind = id ~= nil and S.text(id) or ""
    if kind == "" then
      return name
    end
    return string.format("%s (%s)", name, kind)
  end

  -- The plate's player: its selected status handle, else `fallback` (0 = none).
  function S.selected_chara(fallback)
    if type(GetPersonalPlateSelectCharaStHdlAuto) == "function" then
      local ok, v = pcall(GetPersonalPlateSelectCharaStHdlAuto)
      if ok and type(v) == "number" and v ~= 0 then
        return v
      end
    end
    return type(fallback) == "number" and fallback or 0
  end

  -- The retail SetSkillItemLayerName (the card fill points the move detail at the card for one call).
  if S.retail_skill_layer == nil and type(SetSkillItemLayerName) == "function" then
    S.retail_skill_layer = SetSkillItemLayerName
  end
  VRFW.host.wrap("SetSkillItemLayerName", function(orig)
    S.retail_skill_layer = S.retail_skill_layer or orig
    return function(...)
      S.skill_layer_args = {...}
      return orig(...)
    end
  end)
end)()
;(function()
@SPIRIT_PAGE_SLOTS@
end)()
;(function()
@SPIRIT_PAGE_CARD@
end)()
;(function()
@SPIRIT_PAGE_WINDOWS@
end)()
;(function()
@SPIRIT_PAGE_FORMS@
end)()
;(function()
  local S = VictoryRoadDeluxe.spirit_page
  local L = S.LAYOUT.layers
  local RETRY_FRAMES = S.LAYOUT.show.retry_frames

  -- The page's layers hidden (the plate opens every layer of the menu; they show only on the Spirit page).
  function S.hide_layer()
    pcall(S.hide_extras)
    for _, layer in ipairs({L.card, L.row, L.face}) do
      if S.exists(layer) and VRFW.host.layers.shown(layer, 0) then
        VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, layer, 0, false)
      end
    end
    -- The move row's own badge slots (the shout badge) hide with the row.
    pcall(VRFW.move_badges.follow_rows)
  end

  local function ShowInner(chara, retry)
    S.hide_windows()
    S.attach(true)
    S.on = true
    S.opened = false
    local view = S.form_view ~= nil and S.form_view(chara) or nil
    if view ~= nil then
      S.mix_view = view
    end
    local skill = S.slots.shown(chara)
    local shown, how
    if skill ~= 0 then
      shown, how = S.show_skill(skill, chara)
      if not shown then
        local left = retry ~= nil and retry.left or RETRY_FRAMES
        if left > 0 then
          S.hide_layer()
          S.pending = {chara = chara, left = left - 1, settle = retry ~= nil and retry.settle or nil}
          return
        end
        S.log("card failed", string.format("%08X", skill), tostring(how))
      end
    else
      shown, how = S.show_empty(), "empty"
    end
    if shown then
      if S.opened and (retry == nil or not retry.settle) then
        -- a layer opened in this draw is usable next frame: drawn once more
        S.pending = {chara = chara, left = RETRY_FRAMES, settle = true}
      end
      return
    end
    S.hide_layer()
    how = S.show_fallback(skill, chara)
    S.log("show", VRFW.ids.unsigned(chara), string.format("%08X", skill), how)
  end

  -- Draws the page for card `chara` (never re-entered from a callback its own drawing fires).
  function S.show(chara, retry)
    if S.page_type() == nil or not S.exists(L.status) or S.in_show then
      return
    end
    S.in_show = true
    S.pending = nil
    local ok, err = pcall(ShowInner, chara, retry)
    S.in_show = false
    if not ok then
      S.log("show failed", tostring(err))
    end
  end

  -- Nothing of the page, the retail attach rows back.
  function S.hide()
    S.pending = nil
    S.hide_layer()
    if not S.on then
      return
    end
    S.on = false
    S.hide_windows()
    S.reset_detail()
    S.attach(false)
  end

  local function OnPage()
    return S.on and S.shown_type ~= nil and S.shown_type == S.page_type()
  end

  -- The page change (chained by the player page block): the page draws on its type, hides on every other.
  function S.page_change(fname, under, a1, a2, ...)
    local r = table.pack(under(a1, a2, ...))
    S.shown_type = a2
    if a2 ~= S.page_type() then
      S.hide()
    elseif fname == "ChangePersonalPlatePageByCharaParamId" then
      S.show(0)
    else
      local chara = S.selected_chara(a1)
      if chara == 0 then
        S.hide()                              -- no player focused (an empty slot)
      else
        S.show(chara)
      end
    end
    return table.unpack(r, 1, r.n)
  end

  -- The relayed L3 (VictoryRoadDeluxe.on_plate_key, the screen's L3 row): switches a player with both halves between
  -- them; true = the key is taken.
  function S.switch_key()
    if not OnPage() then
      return false
    end
    local chara = S.selected_chara(nil)
    if chara == 0 or not S.slots.can_switch(chara) then
      return false
    end
    S.mix_view = not S.mix_view
    VRFW.host.command(@crc:CMND_SND_PLAY_SE@, S.LAYOUT.switch.sound)
    S.show(chara)
    return true
  end
  VRFW.host.install_at_init(function()
    if type(VictoryRoadDeluxe.on_plate_key) == "function" then
      VictoryRoadDeluxe.on_plate_key("VictoryRoadDeluxe.spirit_page.l3", VictoryRoadDeluxe.PLATE_KEY_L3, S.switch_key)
    end
  end)

  -- The page's layers stay hidden off the page: a callback of one of them (the plate opens every layer of the menu) marks
  -- the guard due and the next PostStep hides them once, not every frame and not once per callback of a burst. The
  -- callbacks of the plate's other layers leave it alone (they marked it due ~60 times a frame, audit 2026-11-29 P1).
  S.guard_due = true
  local OWN = {}
  for _, name in ipairs({"card", "row", "face", "tension", "armour_tag", "peg_pool"}) do
    if L[name] ~= nil then
      OWN[L[name]] = true
    end
  end
  local function Guard()
    if not S.guard_due or S.in_show then
      return
    end
    S.guard_due = false
    if not OnPage() then
      S.hide_layer()
    end
  end

  local function Retry()
    local p = S.pending
    if p == nil or S.in_show then
      return
    end
    if not OnPage() then
      S.pending = nil
      return
    end
    S.show(p.chara, p)
  end

  -- PostStep's results, once the guard and the retry ran (no table per call: PostStep runs many times a frame)
  local function AfterPostStep(...)
    pcall(Guard)
    pcall(Retry)
    return ...
  end
  -- a wrapped function's results, with the guard marked due
  local function GuardDue(...)
    S.guard_due = true
    return ...
  end

  for _, fname in ipairs({"OnSetupLayer", "OnOpenLayer", "OnOpenEndLayer", "OnCloseLayer"}) do
    VRFW.host.wrap(fname, function(orig)
      return function(layer, ...)
        if OWN[layer] then
          return GuardDue(orig(layer, ...))
        end
        return orig(layer, ...)
      end
    end)
  end
  VRFW.host.wrap("PostStep", function(orig)
    return function(...)
      return AfterPostStep(orig(...))
    end
  end)

  -- The plate's own visibility passes may show every layer again: the guard is due after each.
  for _, fname in ipairs({"SetVisiblePersonalPlateLayerAll", "SetVisibleStatusBaseChildLayerAll"}) do
    VRFW.host.wrap(fname, function(orig)
      return function(...)
        return GuardDue(orig(...))
      end
    end)
  end

  VRFW.host.wrap("SetPersonalPlateType", function(orig)
    return function(kind, ...)
      S.plate_type = kind or 0
      return orig(kind, ...)
    end
  end)

  -- The status base opens with the page's attach rows off.
  VRFW.host.wrap("OnSetupStatusBaseLayer", function(orig)
    return function(layer, inst, ...)
      local r = table.pack(orig(layer, inst, ...))
      if layer == L.status and (inst == nil or inst == 0) then
        S.on = false
        S.pending = nil
        S.card_base, S.face_base = nil, nil  -- a new plate: the card's and the header's own places are read again
        pcall(S.hide_layer)
        for _, a in ipairs(S.LAYOUT.attach) do
          VRFW.host.menu_command(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, L.status, 0, a.rows[3], false)
        end
      end
      return table.unpack(r, 1, r.n)
    end
  end)

  -- The retail page refresh draws the Spirit page instead on its type.
  VRFW.host.wrap("UpdatePageInfo", function(orig)
    return function(...)
      if S.shown_type ~= nil and S.shown_type == S.page_type() then
        local chara = S.selected_chara(nil)
        if chara == 0 then
          S.hide()
        else
          S.show(chara)
        end
        return
      end
      local r = table.pack(orig(...))
      S.hide()
      return table.unpack(r, 1, r.n)
    end
  end)
end)()
