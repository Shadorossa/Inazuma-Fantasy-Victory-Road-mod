-- lua_patch.scope: lazy

-- BasicQOL full-screen event preview: plays an event over the open menus with players of a team, their models held by
-- the one-model menu. One player for every preview: the special moves' cut-ins (graft basicqol_tech_preview), the
-- goal celebrations (410_celebration_preview.lua) and the special tactics (graft basicqol_equip_pickers).
-- Values: options.toml [config.tech_preview]; docs/mods/basicqol.md B9.
BasicQOL = BasicQOL or {}
if BasicQOL.event_preview == nil then
  local C = VRFW.commands
  local P = {
    busy = false,   -- a preview plays (or its screen is being given back)
    co = nil,       -- its coroutine, resumed by frame()
    run = nil,      -- what the play changed, for restore()
    configs = {},   -- screen -> its tunables
  }
  BasicQOL.event_preview = P

  -- The parameter that says the performer's model is built; the other models add their number.
  local READY_KEY = "basicqol_tp_model_ready"
  -- The waits of the preview, real seconds.
  local FADE_WAIT_S, CARRIER_OPEN_S, END_WAIT_S = 2, 4, 10
  -- Look flags of a menu model's kit (retail SetupCharaModel): the keeper version of the kit, the captain's armband.
  local KEEPER_FLAG, CAPTAIN_FLAG = 2, 8
  -- CMND_GET_TEAM_SET_INFO fields: the set's kit (uniform id), whether a member is the captain.
  local KIT_FIELD, CAPTAIN_FIELD = 7, 8
  -- CMND_REJECT_ALIGN_HUMAN item: a member's shirt number.
  local NUMBER_ITEM = 2
  -- The backdrop screen opened over the veiled menus: the game's menu background in the background pass, under the
  -- event's actors (VRFW Features/MenuEngine/Menus/backdrop/).
  local BACKDROP = VRFW.crc32("vrfw_backdrop_menu")
  -- Draw planes of the effects hung on a card's layers: BEHIND, under the event, while it plays; IN_MENU is the plane
  -- the game gives those effects back (retail team_dock_formation_menu).
  local BEHIND, IN_MENU = 1, 2
  -- The character the game's scenes play the ball with: drawn as the ball of the team in use (docs/framework/ball.md).
  local BALL = "b000001"
  -- The effect's number on its layer instance (a card hangs one of each).
  local FIRST_EFFECT = 0

  -- An unsigned 32-bit id as 8 hex digits (string.format of a number above 2^31 is not safe in the game's Lua).
  function P.hex(v)
    return VRFW.ids.hex_text(v):sub(3)
  end

  function P.log(...)
    local t = {}
    for i = 1, select("#", ...) do t[#t + 1] = tostring((select(i, ...))) end
    P.logger = P.logger or VRFW.logger.new("basicqol_event_preview")
    P.logger(table.concat(t, " "))
  end

  -- The tunables of a preview from `screen` (nil = the special moves' screens; else a section of
  -- options.toml whose lists join the common ones), through the script; nil until it answers.
  function P.config(screen)
    local key = screen or ""
    if P.configs[key] == nil then
      local c = VRFW.host.command(C.BASICQOL_TECH_PREVIEW_CFG, key)
      if type(c) == "table" then P.configs[key] = c end
    end
    return P.configs[key]
  end

  local function has(menu)
    return VRFW.host.menu_command(C.IS_EXIST_MENU_OBJECT, menu) == true
  end

  -- "" when a preview may play here (a need_any menu open, no off_with one), else why not.
  function P.context(c)
    if c == nil then return "no config answer (scripts busy or off)" end
    for _, m in ipairs(c.off_with or {}) do
      if has(m) then return "off with menu " .. P.hex(m) .. " open" end
    end
    for _, m in ipairs(c.need_any or {}) do
      if has(m) then return "" end
    end
    return "not over the menu-scene team dock"
  end

  -- Yields a frame at a time until cond() holds, at most `seconds` of real time (never frames: menus run at any frame
  -- rate); a wait that runs out is logged with `what`. Returns whether cond() held.
  local function wait(seconds, what, cond)
    local w = VRFW.key_repeat.wait_seconds(seconds)
    w:start()
    while not cond() do
      if w:over() then
        P.log("wait over:", what, "not done within", seconds, "s")
        return false
      end
      coroutine.yield()
    end
    return true
  end

  local function wait_fade()
    wait(FADE_WAIT_S, "the fade", function() return VRFW.host.command(C.BRIGHT_IS_FADE) ~= true end)
  end

  -- Where the screen's list stands: its tab and focused row; nil without a list, or when the game gives no row.
  local function place_of(list)
    if list == nil then return nil end
    local row = VRFW.host.menu_command(C.FOCUSED_ROW, list.rows)
    if type(row) ~= "number" or row < 0 then return nil end
    return {tab = VRFW.host.menu_command(C.FOCUS_INDEX, list.tabs), row = row}
  end

  -- A resumed menu opens its layers again: the list goes to its first tab and its first row, a moment after the
  -- resume. As the game's own item menu does, the tab is named before the resume and the row given back after it.
  local function name_tab(run)
    if run.place ~= nil and type(run.place.tab) == "number" then
      VRFW.host.menu_command(C.FOCUS_MOVE, run.job.list.tabs, run.place.tab)
    end
  end

  -- Waits for the fade that brings the menus back; until it ends the list is put back on its row each time it is built.
  local function give_row_back(run)
    local list, place = run.job.list, run.place
    local tab
    wait(FADE_WAIT_S, "the fade back", function()
      if place ~= nil then
        tab = VRFW.host.menu_command(C.FOCUS_INDEX, list.tabs)
        if tab == place.tab and VRFW.host.menu_command(C.FOCUSED_ROW, list.rows) ~= place.row then
          VRFW.host.menu_command(C.LIST_FOCUS_ROW, list.rows, place.row)
        end
      end
      return VRFW.host.command(C.BRIGHT_IS_FADE) ~= true
    end)
    if place ~= nil then
      P.log("list back on tab", tostring(tab), "of", tostring(place.tab), "row",
        tostring(VRFW.host.menu_command(C.FOCUSED_ROW, list.rows)), "of", place.row)
    end
  end

  -- The chara model id of a squad member's handle (nil when it has none).
  local function model_of(hdl)
    local base = VRFW.host.command(C.CHARA_STATUS, hdl, VRFW.chara_status.CARD)
    local model = VRFW.host.command(C.PARAM_TO_CHARA, base or 0)
    if type(model) ~= "number" or model == 0 then return nil end
    return model
  end

  -- The kit a member wears in team set `set` in his role (`keeper`): { uniform, number, flags }, as the team dock's
  -- model view dresses him; the card look run time then gives the team's kit combination or keeper swap for that role.
  -- His worn outfit, else his switched-on card look, wins over the kit (VRFW.worn_look). `uniform` is an unsigned
  -- 32-bit id (a crc, often from 2^31 up). nil when the set has no kit and he wears no look of his own.
  local function kit_of(set, hdl, keeper)
    if type(set) ~= "number" or set < 0 then return nil end
    local flags = keeper and KEEPER_FLAG or 0
    local okk, kit = VRFW.host.command(C.GET_TEAM_SET_INFO, set, 0, KIT_FIELD)
    local uniform = VRFW.ids.unsigned(VRFW.worn_look(hdl, okk == true and type(kit) == "number" and kit or 0, flags))
    if uniform == 0 then return nil end
    local hasc, captain = VRFW.host.command(C.GET_TEAM_SET_INFO, set, 0, CAPTAIN_FIELD, hdl)
    if hasc == true and captain == true then flags = flags + CAPTAIN_FLAG end
    local number = 0
    local oks, slot = VRFW.host.command(C.GET_TEAM_CHARA_INDEX, set, 0, hdl)
    if oks == true and type(slot) == "number" then
      local okn, n = VRFW.host.command(C.REJECT_ALIGN_HUMAN, set, 0, slot, NUMBER_ITEM)
      if okn == true and type(n) == "number" then number = n end
    end
    return {uniform = uniform, number = number, flags = flags}
  end

  -- Holds the cast in the one-model menu (hidden), every model at once: the performer on the carrier layer, the rest
  -- (partners, opponents, the models the event loads by name) on the instances of the cast layer. `holds` rows are
  -- {name, model, skip, kit, row}; each row set gets `ready` (1 built, 2 gave up or no instance left, nil no answer).
  local function hold(c, holds)
    local run = P.run
    run.carrier_opened = false
    if not has(c.carrier) then
      VRFW.host.command(C.OPEN_MENU_OBJECT, c.carrier)
      run.carrier_opened = true
    end
    wait(CARRIER_OPEN_S, "the carrier menu's opening", function()
      local loading = VRFW.host.command(C.IS_OPENING_MENU_OBJECT, c.carrier)
      return has(c.carrier) and not (loading == true)
    end)
    coroutine.yield()
    run.carrier_set = true
    for i, h in ipairs(holds) do
      h.layer, h.inst, h.open = c.carrier_layer, 0, 0
      if i > 1 then h.layer, h.inst, h.open = c.cast_layer, i - 2, 1 end
      h.key = VRFW.crc32(i == 1 and READY_KEY or READY_KEY .. "_" .. (i - 1))
      VRFW.param.clear(h.key)
      if not h.skip then
        -- the kit as one argument: the cross-call drops a call with more than 8 arguments after menu and name. The
        -- uniform id goes as unsigned decimal text: the game's string.format("%d") refuses numbers from 2^31 up (its C
        -- long is 32 bits; owner log 2026-12-08: «bad argument #2 to 'format'», every play failed before any model)
        local kit = h.kit and string.format("%s %d %d", VRFW.ids.decimal_text(h.kit.uniform), h.kit.number, h.kit.flags)
          or ""
        local set = VRFW.host.command(C.CROSS_CALL, c.carrier, "BasicQOL.tp_carrier.carrier", "set", h.layer, h.model,
          h.inst, h.open, h.key, kit, h.row or 0)
        if set ~= true then P.log("carrier: set of", h.name, "not run by the carrier menu:", tostring(set)) end
        run.cast[#run.cast + 1] = h
      end
    end
    wait(c.model_wait_s, "the cast's models", function()
      local left = 0
      for _, h in ipairs(holds) do
        if h.ready == nil and not h.skip then
          if VRFW.param.has(h.key) then
            h.ready = VRFW.param.get(h.key)
          else
            VRFW.host.command(C.CROSS_CALL, c.carrier, "BasicQOL.tp_carrier.carrier", "poll", h.layer, h.key, h.inst)
            if VRFW.param.has(h.key) then h.ready = VRFW.param.get(h.key) else left = left + 1 end
          end
        end
      end
      return left == 0
    end)
    for _, h in ipairs(holds) do
      VRFW.param.clear(h.key)
    end
    P.log("carrier", "menu opened", tostring(run.carrier_opened), "models", #run.cast)
  end

  -- The cast of the preview: the seats and by-name models the event wants (CMND_VRFW_ANIM_PREVIEW_CAST), filled by the
  -- caller (job.cast), held, and given as the CMND_VRFW_ANIM_PREVIEW arguments 1-5 (the performer's model name and body;
  -- partners, opponents as `model:body,…`; the held models `model,…`, the ones the event binds). The performer is the
  -- job's own, else the one of the cast's answer; an event with no player seat has none.
  local function seat_cast(job)
    local players, opponents, named = VRFW.host.command(C.VRFW_ANIM_PREVIEW_CAST, job.event)
    local cast = type(players) == "number" and job.cast(players, opponents or 0) or nil
    if type(cast) ~= "table" then cast = {} end
    local holds, by_name = {}, {}
    local lead = job.hdl ~= nil and job or cast.performer or {}
    local model = lead.hdl ~= nil and model_of(lead.hdl) or nil
    -- every player wears the kit of the cast's team set for his role (owner 2026-12-07); the by-name models (ball,
    -- keshins) none. Row 1 is the performer's carrier layer, also when it has no model (`skip`: not set, not bound)
    holds[1] = {name = lead.name, model = model or 0, skip = model == nil,
      kit = model ~= nil and kit_of(cast.set, lead.hdl, cast.keeper == true) or nil}
    if model == nil and lead.hdl ~= nil then P.log("carrier: no model id for", P.hex(lead.hdl)) end
    local function add(name, id, kit, row)
      if type(name) == "string" and name ~= "" and type(id) == "number" and id ~= 0 and not by_name[name] then
        by_name[name] = true
        holds[#holds + 1] = {name = name, model = id, kit = kit, row = row}
      end
    end
    by_name[lead.name or ""] = true
    for _, seats in ipairs({cast.partners or {}, cast.opponents or {}}) do
      for _, m in ipairs(seats) do add(m.name, model_of(m.hdl), kit_of(cast.set, m.hdl, m.keeper == true)) end
    end
    for _, n in ipairs(VRFW.host.command(C.BASICQOL_PREVIEW_MODELS, named or "") or {}) do
      add(n, VRFW.crc32(n), nil, n == BALL and VRFW.host.command(C.VRFW_BALL_MODEL) or 0)
    end
    if model ~= nil or #holds > 1 then hold(job.config, holds) end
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
    return lead.name or "", lead.body or 1, csv(cast.partners), csv(cast.opponents), table.concat(held, ",")
  end

  -- Puts the effects hung on the cards of `menu` on draw plane `plane`: neither the menu's plane nor its layers' own
  -- visibility reaches them, so a Diamond card's moving frame stayed over the event (owner 2026-12-16). Starts and stops
  -- no effect: one that does not play stays so.
  local function card_effects_plane(c, menu, plane)
    for _, layer in ipairs(c.card_effect_layers or {}) do
      local count = VRFW.host.menu_command(C.GET_CREATE_LAYER_NUM, layer, menu)
      for idx = 0, (type(count) == "number" and count or 0) - 1 do
        for _, effect in ipairs(c.card_effects or {}) do
          VRFW.host.menu_command(C.CARD_EFFECT_PLANE, layer, idx, effect, plane, FIRST_EFFECT, menu)
        end
      end
    end
  end

  -- Everything the play changed, given back in reverse (also after an error).
  function P.restore(why)
    local run = P.run
    if run == nil then
      P.busy = false
      return
    end
    local c = run.job.config
    P.run = nil
    if run.running then VRFW.host.command(C.VRFW_ANIM_LIVE_CTL, "release", 0) end
    VRFW.host.command(C.FADE, 1, 0)
    if run.backdrop then VRFW.host.command(C.CLOSE_MENU_OBJECT, BACKDROP) end
    VRFW.menu_veil.show(run.veiled)
    for _, m in ipairs(run.veiled) do card_effects_plane(c, m, IN_MENU) end
    name_tab(run)
    for i = #run.suspended, 1, -1 do
      VRFW.host.menu_command(C.MENU_RESUME, run.suspended[i])
    end
    if run.carrier_set then
      for i = #run.cast, 1, -1 do
        local h = run.cast[i]
        VRFW.host.command(C.CROSS_CALL, c.carrier, "BasicQOL.tp_carrier.carrier", "end", h.layer, 0, h.inst, h.open)
      end
      if run.carrier_opened then VRFW.host.command(C.CLOSE_MENU_OBJECT, c.carrier) end
    end
    if type(VRFW.top_bar.hide) == "function" then pcall(VRFW.top_bar.hide, false) end
    if run.bgm then VRFW.host.command(C.BGM_RESUME) end
    VRFW.host.command(C.FADE, 0, c.fade_s or 0.3)
    P.busy = false
    if run.job.on_busy ~= nil then run.job.on_busy(false) end
    P.log("back to the list:", why, "menus veiled", #run.veiled)
  end

  -- The back key (pad B / Back, keyboard Esc / Backspace) while the event plays: read from the devices (VRFW.grid's raw
  -- reader), since the list's menus are stopped and their menu input answers nothing (owner 2026-12-08: Esc never ended
  -- it); asked only when the key news moved (keys_version). `r` = { keys, news, down }; true on a press made during the
  -- play (a key already down at the first read is no press).
  local function back_pressed(r)
    local news = VRFW.input_news.keys_version()
    if news == r.news then return false end
    r.news = news
    r.keys:tick()
    local down = r.keys:down("back")
    local press = down and r.down == false
    r.down = down
    return press
  end

  -- The coroutine of one preview (resumed by frame()).
  local function play(job)
    local c, run = job.config, P.run
    P.log("play", job.note, job.event)
    if type(VRFW.top_bar.hide) == "function" then pcall(VRFW.top_bar.hide, true) end
    VRFW.host.command(C.BGM_STOP, c.bgm_fade_s or 0.5)
    run.bgm = true
    VRFW.host.command(C.FADE, 1, c.fade_s or 0.3)
    wait_fade()
    -- Holds the cast under the black.
    local name, body, partners, opponents, held = seat_cast(job)
    P.log("cast of", job.event, "performer", name, "body", body, "partners", partners, "opponents", opponents)
    local slot, notes = VRFW.host.command(C.VRFW_ANIM_PREVIEW, job.event, name, body, partners, opponents, held)
    P.log("preview slot", tostring(slot), tostring(notes))
    if type(slot) ~= "string" or slot == "" then
      P.restore("no preview slot")
      return
    end
    -- The menus off the screen as one set (VRFW.menu_veil: every layer instance, the common header, background, cards
    -- and the layers other mods add included; the old MENU_HIDE plus layer lists left the formation screen and the
    -- celebration list drawn, owner 2026-12-19): hide_menus also stopped, veil_menus and the list's parent menu only
    -- veiled. Then the backdrop screen: the menu background under the event, the same for every preview.
    local done = {}
    local function veil(m, stop)
      if m ~= nil and m ~= 0 and not done[m] and has(m) then
        done[m] = true
        if stop then
          VRFW.host.menu_command(C.MENU_SUSPEND, m)
          run.suspended[#run.suspended + 1] = m
        end
        run.veiled[#run.veiled + 1] = m
      end
    end
    for _, m in ipairs(c.hide or {}) do veil(m, true) end
    for _, m in ipairs(c.veil_menus or {}) do veil(m, false) end
    local okp, parent = pcall(function() return MENU_DEF.GetParentMenuID() end)
    if okp and type(parent) == "number" then veil(parent, false) end
    P.log("menus veiled", #run.veiled, "layer instances", VRFW.menu_veil.hide(run.veiled))
    for _, m in ipairs(run.veiled) do card_effects_plane(c, m, BEHIND) end
    VRFW.host.command(C.OPEN_MENU_OBJECT, BACKDROP)
    run.backdrop = true
    wait(CARRIER_OPEN_S, "the backdrop screen's opening", function()
      local loading = VRFW.host.command(C.IS_OPENING_MENU_OBJECT, BACKDROP)
      return has(BACKDROP) and not (loading == true)
    end)
    if (c.backdrop or 0) ~= 0 then VRFW.host.command(C.EXEC_CRAFT_OBJ_ID, c.backdrop) end
    run.running = true   -- P.restore gives the pause back if the coroutine stops while the event plays
    local back = {keys = VRFW.grid.keys({pad = true})}
    -- the event plays at most [config.tech_preview] max_seconds of real time
    local ran, phase, _, _, ended = VRFW.event_scene.play(slot, {black = false, fade_in = c.fade_s or 0.3,
      start_wait = c.max_s, guard = c.max_s, end_wait = END_WAIT_S, label = "event preview " .. slot,
      skip = function() return c.back_skips == 1 and back_pressed(back) end})
    P.log("run", slot, "model held", tostring(held), "menus veiled", #run.veiled, "->", tostring(ran), phase)
    if phase == "refused" then
      P.restore("not played: the live player refused it (event_scene log)")
      give_row_back(run)
      return
    end
    -- the list comes back only once the back key is up: its own back row must not take the press that ended the event
    if ended then
      wait(c.max_s, "the back key's release", function()
        back_pressed(back)
        return not back.down
      end)
    end
    P.restore("played (" .. phase .. ")")
    give_row_back(run)
  end

  local function resume(...)
    local ok, e = coroutine.resume(P.co, ...)
    if not ok then
      P.log("play failed:", e)
      P.co = nil
      P.restore("error")
    elseif coroutine.status(P.co) == "dead" then
      P.co = nil
    end
  end

  -- Starts a preview from a screen's Step (that Step then goes through frame()); false while one plays or where none
  -- may. `job`: { config (P.config), event, hdl, name, body: the performer's handle, model name and body rig (nil = the
  -- cast's answer names him); note: the caller's words in the log; cast(players, opponents) -> { set, keeper, performer,
  -- partners, opponents }: the team set whose kit they wear and who fills the event's other seats, as
  -- CMND_BASICQOL_TECH_PREVIEW_CAST and CMND_BASICQOL_TACTIC_PREVIEW_CAST answer; on_busy(on): runs at the
  -- start and at the end; list = { tabs, rows }: the tab bar and list layers of the screen, whose tab and row come back
  -- after the preview (nil = the screen keeps them itself) }.
  function P.start(job)
    local why = P.context(job.config)
    if P.busy or why ~= "" then
      P.log("not played:", P.busy and "a preview plays" or why)
      return false
    end
    P.busy = true
    P.run = {job = job, place = place_of(job.list), suspended = {}, veiled = {}, cast = {}}
    if job.on_busy ~= nil then job.on_busy(true) end
    P.co = coroutine.create(play)
    resume(job)
    return true
  end

  -- The Step of a screen that previews: the screen's own Step (`prev`) stands still while a preview plays, and the
  -- preview goes one frame on.
  function P.frame(prev, ...)
    if P.busy and P.co == nil then P.restore("left busy") end
    local r = not P.busy and table.pack(prev(...)) or {n = 0}
    if P.co ~= nil then resume() end
    return table.unpack(r, 1, r.n)
  end
end
