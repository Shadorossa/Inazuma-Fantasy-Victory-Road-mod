-- The Spirit page of the player page: the player's Spirit and Mix side by side (owner 2026-12-05, variant C), each a cut
-- band with its portrait, own move and gauges, the armour badge under the Spirit band. Declared by the Spirit part
-- (mods/VictoryRoadDeluxe/Content/Techniques/Hypertechniques/Spirit/spirit_page), which delegates its page change and hide here.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.spirit_page = type(VictoryRoadDeluxe.spirit_page) == "table" and VictoryRoadDeluxe.spirit_page or {}
@SPIRIT_CARD@
;(function()
  local S = VictoryRoadDeluxe.spirit_page
  S.STEM = "personal_plate_menu"                                 -- the player page menu this block runs in (graft.toml)
  S.LAYOUT = @LAYOUT@
  local L = S.LAYOUT.layers
  S.C = {LIST_VISIBLE = VRFW.commands.LAYER_VISIBLE_ALL, TENSION_SCALE = 3413028567}   -- (list, on); (team info, global) -> the team's tension scale
  S.PRIM_TENSION, S.PRIM_POWER = @crc:num_tension01@, VRFW.card_prims.PAGE1_NUMBER          -- the move window's tension and power number primitives
  S.NAME_STYLE_AURA = 11                                         -- SKILL_NAME style of an aura window's title
  S.SKILL_LAYER_POINT = @crc:soccer11_15_skill_detail_check_button_guide@                               -- the move detail's attach point while no fill named one
  S.on = false                                                   -- whether the page's attach rows are switched on now
  S.plate_type = 0                                               -- SetPersonalPlateType (the rpg locator set)
  S.shown_type = nil                                             -- the plate's page type
  S.pending = nil                                                -- {chara, left, settle}: a card drawn again next frames
  S.attached = nil                                               -- the attach row set this page wrote last (S.attach)
  S.drawn = nil                                                  -- what the page shows now (S.draw_key), nil = nothing
  S.stale = false                                                -- a menu opened or closed since the last draw
  S.in_show = false
  S.page_hidden = false                                          -- the plate's stats page is hidden (nothing drawn)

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

  -- The page's own layers: the plate opens and closes them with the screen (default group flags, Menus/spirit_page.toml)
  -- and each instance is hidden at its setup (VRFW.paint.hidden): their layout defaults (template move rows, «Armadura»
  -- badge, tension gauges, the card's window) never draw off the Spirit page. The page shows and hides them only through
  -- S.show_instance, so every later setup of an instance takes the page's state again.
  S.own = {}
  local own_layers = {}
  for _, name in ipairs({"card", "row", "face", "tension", "armour_tag", "peg_pool"}) do
    if L[name] ~= nil then
      S.own[L[name]] = true
      own_layers[#own_layers + 1] = L[name]
    end
  end
  VRFW.paint.hidden(own_layers)

  -- Opens instance `inst` of retail window `layer` once (a layer opened here is usable from the next frame); the page's
  -- own layers are never opened here (one opened outside the screen's close would hold the closing plate).
  function S.open(layer, inst)
    if not S.own[layer] and S.exists(layer) and VRFW.host.layers.open(layer, inst) ~= true then
      VRFW.host.menu_command(@crc:CMND_OPEN_LAYER@, layer, inst)
      S.opened = true
    end
  end

  -- Shows (on true) or hides instance `inst` of the page's own layer `layer`.
  function S.show_instance(layer, inst, on)
    VRFW.paint.show(layer, inst, on)
  end

  function S.hide_instance(layer, inst)
    S.show_instance(layer, inst, false)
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
    return VRFW.host.text(id)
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

  -- The page's name of the aura kind of `skill` ([kind_texts]; "" when it has none).
  function S.kind_text(skill)
    local t = VictoryRoadDeluxe.spirit_card.aura_type(skill)
    local id = t ~= nil and S.LAYOUT.kind_texts[t] or nil
    return id ~= nil and S.text(id) or ""
  end

  -- «Name (kind)»: the aura kind of `skill` after its name.
  function S.with_kind(name, skill)
    local kind = S.kind_text(skill)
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
end)()
;(function()
@SPIRIT_PAGE_SLOTS@
end)()
;(function()
@SPIRIT_PAGE_CARD@
end)()
;(function()
@SPIRIT_PAGE_CUT@
end)()
;(function()
@SPIRIT_PAGE_WINDOWS@
end)()
;(function()
  local S = VictoryRoadDeluxe.spirit_page
  local L = S.LAYOUT.layers
  local RETRY_FRAMES = S.LAYOUT.show.retry_frames

  -- The page's layers hidden (the plate opens every layer of the menu; they show only on the Spirit page).
  function S.hide_layer()
    pcall(S.hide_extras)
    S.hide_instance(L.card, 0)
    -- The move row's own badge slots (the shout badge) hide with the row.
    pcall(VRFW.move_badges.follow_rows)
  end

  -- What a draw of card `chara` shows: the card, the plate's locator set and the halves with the levels they still need.
  local function DrawKey(chara, halves)
    return string.format("%s:%s:%s:%s:%s:%s", tostring(chara), tostring(S.plate_type), tostring(halves.aura),
      tostring(halves.mix), tostring(halves.aura_need), tostring(halves.mix_need))
  end

  -- The page's draw goes stale when a menu opens or closes anywhere (an edit made on another screen: skill board,
  -- training, team change); subscribed once, from the first draw (a callback).
  local listening = false
  local function Listen()
    if listening then
      return
    end
    listening = true
    local presence = VRFW.menu and VRFW.menu.presence
    if presence == nil or not presence.on_change("VictoryRoadDeluxe.spirit_page@" .. tostring(S):gsub("^table: ", ""),
        function() S.stale = true end) then
      S.log("no menu news reaches the plate: the Spirit page draws at every page refresh")
      S.deaf = true
    end
  end

  -- True when the page already shows card `chara` as it is now: a refresh of the same card draws nothing again. The
  -- formation screen refreshes the plate at every focus event (with the mouse over a card, every frame: owner log
  -- 2026-12-06, ~9 full draws of the page a frame for 7 s).
  function S.current(chara)
    if not S.on or S.drawn == nil or S.pending ~= nil or S.stale or S.deaf or chara == 0 then
      return false
    end
    local halves = S.slots.of(chara) or {aura = 0, mix = 0}
    return S.drawn == DrawKey(chara, halves)
  end

  local function ShowInner(chara, retry)
    Listen()
    if S.page_news_missing then
      S.page_news_missing = false
      S.log("no player page block in this screen: the page's layers do not follow a hidden stats page")
    end
    S.hide_windows()
    S.attach(true)
    S.on = true
    S.opened = false
    S.drawn, S.stale = nil, false
    local halves = S.slots.of(chara) or {aura = 0, mix = 0}
    local shown, how = S.show_card(chara, halves)
    if not shown then
      local left = retry ~= nil and retry.left or RETRY_FRAMES
      if left > 0 then
        S.hide_layer()
        S.pending = {chara = chara, left = left - 1, settle = retry ~= nil and retry.settle or nil}
        return
      end
      S.log("card failed", string.format("%08X / %08X", halves.aura, halves.mix), tostring(how))
    end
    if shown then
      if S.opened and (retry == nil or not retry.settle) then
        -- a layer opened in this draw is usable next frame: drawn once more
        S.pending = {chara = chara, left = RETRY_FRAMES, settle = true}
      end
      S.drawn = DrawKey(chara, halves)
      return
    end
    S.hide_layer()
    local skill = halves.aura ~= 0 and halves.aura or halves.mix
    how = S.show_fallback(skill, chara)
    S.drawn = DrawKey(chara, halves)
    S.log("show", VRFW.ids.unsigned(chara), string.format("%08X", skill), how)
  end

  -- Draws the page for card `chara` (never re-entered from a callback its own drawing fires).
  function S.show(chara, retry)
    if S.page_type() == nil or not S.exists(L.status) or S.in_show or S.page_hidden then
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
    S.drawn = nil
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
    -- the Spirit page of the card it already shows: the game's page change (positions, its offset animation, every
    -- status child hidden) and the draw would only be made again
    if a2 == S.page_type() and a2 == S.shown_type and fname ~= "ChangePersonalPlatePageByCharaParamId"
        and S.current(S.selected_chara(a1)) then
      return
    end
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

  -- PostStep's results, once a pending card draw ran (no table per call: PostStep runs many times a frame)
  local function AfterPostStep(...)
    if S.pending ~= nil then
      pcall(Retry)
    end
    return ...
  end
  VRFW.host.wrap("PostStep", function(orig)
    return function(...)
      return AfterPostStep(orig(...))
    end
  end)

  VRFW.host.wrap("SetPersonalPlateType", function(orig)
    return function(kind, ...)
      S.plate_type = kind or 0
      return orig(kind, ...)
    end
  end)

  -- The status base opens with the page's attach rows off.
  VRFW.host.on(S.STEM, "OnSetupStatusBaseLayer", {id = "VictoryRoadDeluxe.spirit_page_setup", phase = "after",
    fn = function(_, layer, inst)
      if layer == L.status and (inst == nil or inst == 0) then
        S.on = false
        S.pending = nil
        S.drawn = nil
        S.attached = nil                    -- the game wrote the attach rows again (personal_plate_inc)
        S.bases = nil                       -- a new plate: the layout places of the card's pieces are read again
        pcall(S.hide_layer)
        for _, a in ipairs(S.LAYOUT.attach) do
          VRFW.host.menu_command(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, L.status, 0, a.rows[3], false)
        end
      end
    end})

  -- The retail page refresh draws the Spirit page instead on its type (the retail refresh does not run then).
  VRFW.host.on(S.STEM, "UpdatePageInfo", {id = "VictoryRoadDeluxe.spirit_page_draw", phase = "before", fn = function()
    if S.shown_type ~= nil and S.shown_type == S.page_type() then
      local chara = S.selected_chara(nil)
      if chara == 0 then
        S.hide()
      elseif not S.current(chara) then
        S.show(chara)
      end
      return VRFW.host.HALT
    end
  end})
  VRFW.host.on(S.STEM, "UpdatePageInfo", {id = "VictoryRoadDeluxe.spirit_page_draw", phase = "after", fn = function()
    S.hide()
  end})

  -- The stats page hidden (V «Ocultar estadísticas», the bank's search) takes the page's layers with it: they are
  -- separate layers on the page's attach rows, which a hidden page does not hide. Shown again, the page draws again.
  local player_page = VictoryRoadDeluxe.player_page
  if type(player_page) == "table" and type(player_page.on_page_shown) == "function" then
    player_page.on_page_shown("VictoryRoadDeluxe.spirit_page", function(shown)
      if not shown then
        S.page_hidden = true
        S.hide()
      elseif S.page_hidden then
        S.page_hidden = false
        local chara = S.selected_chara(nil)
        if S.shown_type ~= nil and S.shown_type == S.page_type() and chara ~= 0 then
          S.show(chara)
        end
      end
    end)
  else
    S.page_news_missing = true                -- logged at the first draw (no engine call at load)
  end
end)()
