-- ability_list_menu: the focused aura of the «Habilidades» aura tabs stands as a 3D model in the middle, right of the
-- narrow list (aura_list_layout.lua), always as tall ([model] height); the move card goes to the bottom on those tabs
-- (card_place.lua; owner 2026-12-06).
-- Models come from a small cache of model layers ([model] layers, Keshin/Menus/skill_model.toml; owner 2026-12-06:
-- «Sí, precarga», 2-3 models more in memory on this screen): the focused move's model, and the models of the rows just
-- above and below it, built hidden after the focused one shows, so moving to a neighbour shows its model at once. One
-- model builds at a time, each layer through the same VRFW.chara_model path; a layer whose model is outside the focused
-- move and its two neighbours is reused for a new one (its model freed first), the least recently shown first.
-- The rows' moves come from the list's own row draws (UpdateListItem: row instance -> move), the neighbours from the
-- rows' screen y (CMND_LAYER_GLOBAL_POSITION) on each card fill.
-- No bind pose on screen (owner 2026-12-06: a T-pose blink before the animation): the model view keeps a new model
-- hidden until its scene object is live, its clip plays and one more step ran (VRFW.chara_model); each model is parked
-- out of the camera ([model] park) before its build, so a frame the engine draws a just-loaded model in (before any
-- step can hide it) is out of sight, and it shows first at [model] reveal_scale (a dot) for one step, so the frame
-- that evaluates its first pose is not the frame it shows at full size.
-- The Keshin tab's armour (owner 2026-12-07, [model.armour]): Y (an input row, taken in OnFunction) shows the
-- focused keshin's armour instead of the keshin and back: the armour its carrier wears for it, else its first one
-- (CMND_VICTORYROADDELUXE_KESHIN_ARMOUR, scripts VM), its armoured variant card standing as a miximax player does; a
-- new row shows its keshin again; a keshin without armour has no guide entry and Y does nothing. The focused keshin's
-- other model preloads first.
-- Event-driven: the card fill (UpdateSkillDetailWindow) asks for the focused move's model (a cached one shows at once,
-- another after [model] settle_steps), a row draw records its move, a tab, filter or sort that leaves the list empty
-- hides the model, the screen's Back frees them all; Step works only while a model settles, builds, loads its pack, is
-- revealed, preloads or is freed. No model on the skill board's pickers. No engine call while the chunk loads.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.keshin_skill_model = VictoryRoadDeluxe.keshin_skill_model or {}
--@lib vrfw_menu_kit.lua#CharaModel
do
  local K = VictoryRoadDeluxe.keshin_skill_model
  local G = @MODEL@
  local OWNER = "VictoryRoadDeluxe.keshin_skill_model"   -- its name for VRFW.focus.show_kind
  local C = {
    LIST = @crc:team05_03_ability_list@,
    ROW = @crc:team08_02_ability_list_item@,
    TAB_ITEM = @crc:cmn06_20_list_tab_item@,
    OPEN = @crc:CMND_OPEN_LAYER@,
    SKILL_INFO = @crc:CMND_GET_SOCCER_SKILL_INFO@,   -- (move, field) -> known, value
    BOUNDS = @crc:CMND_VRFW_MODEL_BOUNDS@,           -- (chara) -> found, lower x y z, upper x y z (metres)
    CLIP_BOUNDS = @crc:CMND_VRFW_MODEL_CLIP_BOUNDS@, -- (chara, pack, clip) -> found, lowest y, highest y (metres)
    SCALE = @crc:CMND_SET_SCALE_OBJECT@,             -- (model handle, x, y, z)
    POS = @crc:CMND_SET_CHARA_MODEL_POS@,            -- (layer, instance, x, y, z, slot)
    HEIGHT = VRFW.commands.MODEL_HEIGHT,             -- (model handle) -> a built character's height in metres
    FORM = @crc:CMND_VICTORYROADDELUXE_MODE_FORM@,   -- (character) -> the character of his mode form (0: none)
    HOLDER = @crc:CMND_VICTORYROADDELUXE_SLOT_HOLDER@,  -- (move) -> the character of the player carrying it, his card handle
    VS_SET = @crc:CMND_GET_VS_USE_TEAM_SET@,         -- () -> the active team set
    TEAM_SET_INFO = @crc:CMND_GET_TEAM_SET_INFO@,    -- (set, team, field, ...) -> ok, value
    ARMOUR = @crc:CMND_VICTORYROADDELUXE_KESHIN_ARMOUR@,  -- (keshin move) -> armour move, its variant card (0: none)
    LOOK = @crc:CMND_VRFW_AWAKENING_LOOK@,           -- (awakening, element) -> the character effect trigger it shows (0: none)
    LOOK_EFFECTS = @crc:CMND_VRFW_CHARA_TRIGGER_EFFECTS@,  -- (trigger) -> n, then effect, bone for each
    LOAD_EFFECT = @crc:CMND_LOAD_EFFECT@,            -- (effect)
    UNLOAD_EFFECT = @crc:CMND_UNLOAD_EFFECT@,        -- (effect)
    EFFECT_LOADING = @crc:CMND_IS_LOADING_EFFECT@,   -- (kind, effect) -> true while it loads
    EFFECT_SCALE = @crc:CMND_EFF_SET_SCALE@,         -- effect (handle, x, y, z)
  }
  -- CMND_GET_SOCCER_SKILL_INFO fields: the move kind, its aura type and the character its aura shows.
  local INFO = { KIND = 9, AURA = 13, CHARA = 17 }
  -- TEMP diagnostics (owner's next log, 2026-12-06): one line per distinct message, at most LOG_LINES a session (20 were
  -- spent on the keshin tab before a totem was placed), and the model views' own lines up to MODEL_LOG_LINES each.
  local LOG_LINES, MODEL_LOG_LINES = 160, 60
  local logs, logger, said = 0, nil, {}

  local function log(...)
    local parts = table.pack(...)
    for i = 1, parts.n do
      parts[i] = tostring(parts[i])
    end
    local line = table.concat(parts, " ", 1, parts.n)
    if logs >= LOG_LINES or said[line] then
      return
    end
    said[line] = true
    logs = logs + 1
    logger = logger or VRFW.logger.new("VictoryRoadDeluxe keshin_skill_model")
    logger(...)
  end

  -- Field `field` of move `move`, or nil.
  local function info(move, field)
    local ok, known, value = pcall(funcLuaCommand, C.SKILL_INFO, move, field)
    if ok and known == true then
      return value
    end
    return nil
  end

  -- True while the list is the skill board's picker: its board shows the player, so no model stands here (the card is
  -- this screen's all the same, card_place.lua).
  local function picking()
    local pick = VictoryRoadDeluxe.board_pick
    return type(pick) == "table" and (pick.slot or 0) ~= 0
  end

  -- The [model.kinds] entry whose retail aura-type test holds for move `move`, or nil.
  local function kind_of(move)
    if info(move, INFO.KIND) ~= G.aura_category then
      return nil
    end
    local aura = info(move, INFO.AURA)
    if type(aura) ~= "number" then
      return nil
    end
    for _, kind in pairs(G.kinds) do
      local test = rawget(_ENV, kind.test)
      if type(test) == "function" and test(aura) == true then
        return kind
      end
    end
    return nil
  end

  -- The model file's bounds of character `chara` (lower corner, upper corner), or nil when it has none.
  local function bounds_of(chara)
    local found, lx, ly, lz, hx, hy, hz = VRFW.host.command(C.BOUNDS, chara)
    if found ~= true or type(hz) ~= "number" then
      return nil
    end
    return { lx, ly, lz, hx, hy, hz }
  end

  -- The card handle of the active team's captain, else of its first starter (the first member slot holding a player
  -- on the pitch), 0 when there is none; read once per opening of the screen ([model.team]).
  local function captain()
    if K.captain ~= nil then
      return K.captain
    end
    local T, found, first = G.team, 0, nil
    local set = VRFW.host.command(C.VS_SET)
    if type(set) == "number" and set >= 0 then
      for slot = 0, T.slots - 1 do
        local has, hdl = VRFW.host.command(VRFW.commands.TEAM_SET_MEMBER, set, 0, slot, 0)
        if has and type(hdl) == "number" and hdl ~= 0 then
          local ok, is = VRFW.host.command(C.TEAM_SET_INFO, set, 0, T.captain_field, hdl)
          if ok == true and is == true then
            found = hdl
            break
          end
          local placed, position = VRFW.host.command(VRFW.commands.TEAM_SET_MEMBER, set, 0, slot, 1)
          if first == nil and placed and type(position) == "number" and position >= 0 and position <= T.last_starter then
            first = hdl
          end
        end
      end
    end
    K.captain = found ~= 0 and found or (first or 0)
    log("captain", VRFW.ids.unsigned(K.captain), found ~= 0 and "captain" or "first starter")
    return K.captain
  end

  -- The character of card handle `hdl`, or 0.
  local function chara_of_card(hdl)
    local param = VRFW.host.command(VRFW.commands.CHARA_STATUS, hdl, VRFW.chara_status.CARD)
    if type(param) ~= "number" or param == 0 then
      return 0
    end
    local chara = VRFW.host.command(VRFW.commands.PARAM_TO_CHARA, param)
    return type(chara) == "number" and chara or 0
  end

  -- The character move `move` of kind `kind` shows and the card handle of that player (0 when not known), or nil: by
  -- kind.shows, "own" (the default) the aura's character, "form" the mode form of that character (the game's mode
  -- change pairs), "holder" the player whose Spirit or Mix slot carries the move, else (kind.fallback "captain") the
  -- active team's captain or first starter.
  local function chara_of(kind, move)
    local chara, hdl = nil, 0
    if kind.shows == "holder" then
      chara, hdl = VRFW.host.command(C.HOLDER, move)
      if (type(chara) ~= "number" or chara == 0) and kind.fallback == "captain" then
        hdl = captain()
        chara = hdl ~= 0 and chara_of_card(hdl) or 0
      end
    else
      chara = info(move, INFO.CHARA)
    end
    if type(chara) ~= "number" or chara == 0 then
      return nil
    end
    hdl = type(hdl) == "number" and hdl or 0
    if kind.shows == "form" then
      chara = VRFW.host.command(C.FORM, chara)
      if type(chara) ~= "number" or chara == 0 then
        return nil
      end
    end
    return chara, hdl
  end

  -- The active team's kit, read once per opening: its uniform (CMND_GET_TEAM_SET_INFO(set, 0, [model.team] kit_field)),
  -- 0 when there is no active team or no kit.
  local function team_uniform()
    if K.uniform ~= nil then
      return K.uniform
    end
    local set = VRFW.host.command(C.VS_SET)
    local ok, uniform = false, 0
    if type(set) == "number" and set >= 0 then
      ok, uniform = VRFW.host.command(C.TEAM_SET_INFO, set, 0, G.team.kit_field)
    end
    K.uniform = ok == true and type(uniform) == "number" and uniform or 0
    log("team kit", VRFW.ids.unsigned(K.uniform))
    return K.uniform
  end

  -- The kit player card `hdl` wears on a kind with `kit = "team"`, as the player page dresses him: the active team's
  -- uniform, the keeper shirt for a keeper, the captain's band; nil (his default clothes) without a team kit.
  local function kit_of(kind, hdl)
    if kind.kit ~= "team" or hdl == 0 then
      return nil
    end
    local uniform = team_uniform()
    if uniform == 0 then
      return nil
    end
    local T, flags = G.team, 0
    local best = rawget(_ENV, "GetSoccerCharaBestPositionTypeByStHdl")
    if type(best) == "function" then
      local ok, position = pcall(best, hdl)
      if ok and position == T.keeper_position then
        flags = flags + T.keeper_flag
      end
    end
    local set = VRFW.host.command(C.VS_SET)
    local ok, is = VRFW.host.command(C.TEAM_SET_INFO, set, 0, T.captain_field, hdl)
    if ok == true and is == true then
      flags = flags + T.captain_flag
    end
    return { uniform = uniform, flags = flags }
  end

  -- The character effect trigger of the look move `move` shows on the player of card handle `hdl` (his element picks
  -- an element look), or nil: CMND_VRFW_AWAKENING_LOOK, the look the match draws on that awakening.
  local function look_of(move, hdl)
    local element = hdl ~= 0 and VRFW.host.command(VRFW.commands.CHARA_STATUS, hdl, VRFW.chara_status.ELEMENT) or nil
    local trigger = VRFW.host.command(C.LOOK, move, type(element) == "number" and element or -1)
    if type(trigger) ~= "number" or trigger == 0 then
      return nil
    end
    return VRFW.ids.unsigned(trigger)
  end

  -- The lowest and highest height (metres) the shown model reaches playing its menu loop, or the file bounds' when it
  -- plays no loop (a stand clip, or the loop's pack failed and the stand plays instead).
  local function reach_of(model, want, b)
    if want.pack ~= nil and model.clip == want.clip then
      local found, low, high = VRFW.host.command(C.CLIP_BOUNDS, want.chara, want.pack, want.clip)
      if found == true and type(high) == "number" and high > low then
        return low, high
      end
    end
    return b[2], b[5]
  end

  local function place(slot, want, factor)
    local box, b, ppm = G.box, want.bounds, G.px_per_metre
    local handle = funcLuaMenuCommand(VRFW.commands.MODEL_HANDLE, slot.layer, 0, 0)
    if type(handle) ~= "number" or handle == 0 then
      return log("no model handle", VRFW.ids.unsigned(want.chara))
    end
    if b == nil then
      funcLuaCommand(C.SCALE, handle, 1, 1, 1)
      local tall = funcLuaCommand(C.HEIGHT, handle)
      if type(tall) ~= "number" or tall <= 0 then
        return log("no height", VRFW.ids.unsigned(want.chara))
      end
      b = { 0, 0, 0, 0, tall, 0 }
    end
    local left = VictoryRoadDeluxe.aura_list_layout.right_edge() + box.gap
    local width, height = b[4] - b[1], math.max(b[5] - b[2], 0.01)
    local low, high = reach_of(slot.model, want, b)
    -- the model point on the screen line `line`: its rest feet on the ground, or its loop's lowest point on the bottom
    local foot, line = low, box.bottom
    if want.ground then
      foot, line = b[2], box.ground
    end
    -- one body size for every model (owner 2026-12-07): the rest height alone sets it; a loop that lifts an arm or a
    -- prop past the header may pass under it for that moment
    local scale = G.height / height / ppm
    funcLuaCommand(C.SCALE, handle, scale * factor, scale * factor, scale * factor)
    slot.scale = scale * factor
    local x = ((left + box.right) / 2 - G.screen_centre[1]) / ppm - scale * (b[1] + b[4]) / 2
    local y = G.eye_height - (line - G.screen_centre[2]) / ppm - scale * foot
    funcLuaMenuCommand(C.POS, slot.layer, 0, x, y, 0, 0)
    if factor ~= 1 then
      return log("revealing", VRFW.ids.unsigned(want.chara), factor)
    end
    log("placed", string.format(
      "%08X size %.2f x %.2f m rest %.2f to %.2f m reach %.2f to %.2f m %s y %d scale %.3f at %.2f, %.2f",
      VRFW.ids.unsigned(want.chara), width, height, b[2], b[5], low, high, want.ground and "ground" or "bottom", line,
      scale, x, y))
  end


  --- The cache: one entry per model layer ([model] layers): { layer, model = its VRFW.chara_model (nil until first
  --- used), want = the model it holds or builds (nil: free), used = when it last showed }.
  K.slots = {}
  for i, name in ipairs(G.layers) do
    K.slots[i] = { layer = VRFW.crc32(name), model = nil, want = nil, used = 0 }
  end
  --- The focused move's model: { key, slot, wait = settle steps left, placed, reveal } or nil.
  K.focused = nil
  --- The neighbours' models to preload (wants, nearest first), and the keys of the window (focused + neighbours).
  K.queue, K.window = {}, {}
  --- The list's row instances -> the move each draws (UpdateListItem).
  K.rows = {}
  local clock = 0

  -- The Keshin tab's armour ([model.armour]): the kind whose moves have one, and the focused keshin's armour
  -- { move, armour = its move (nil: none), chara = its character, on = shown instead of the keshin }, nil before a fill.
  local ARMOUR = G.armour
  local ARMOUR_KIND = G.kinds[ARMOUR.kind]
  K.armour = nil

  -- The armour of keshin move `move` (unsigned) as K.armour holds it, shown off.
  local function armour_of(move)
    local armour, card = VRFW.host.command(C.ARMOUR, move)
    local chara = type(card) == "number" and card ~= 0 and VRFW.host.command(VRFW.commands.PARAM_TO_CHARA, card) or 0
    if type(armour) ~= "number" or armour == 0 or type(chara) ~= "number" or chara == 0 then
      return { move = move }
    end
    log("armour of", string.format("%08X", move), string.format("%08X", VRFW.ids.unsigned(armour)), chara)
    return { move = move, armour = VRFW.ids.unsigned(armour), chara = chara, on = false }
  end

  -- The model move `move` shows: { key, chara, clip, pack, stand, speed, bounds, ground }, or nil (no model); with
  -- `armour` the focused keshin's armour (K.armour) instead, standing as [model.armour] says.
  local function want_of(move, armour)
    local kind = type(move) == "number" and move ~= 0 and kind_of(move) or nil
    local chara, hdl = nil, 0
    if kind ~= nil and armour ~= nil then
      move, chara, kind = armour.armour, armour.chara, ARMOUR
    elseif kind ~= nil then
      chara, hdl = chara_of(kind, move)
    end
    local bounds = chara ~= nil and bounds_of(chara) or nil
    -- a character without file bounds is built from body parts: shown only for a kind that has a body stand clip
    if chara == nil or (bounds == nil and kind.body_stand == nil) then
      return nil, kind
    end
    -- a declared menu loop replaces the stand clip; the stand stays when its pack does not load
    local stand = bounds ~= nil and kind.stand or kind.body_stand
    local loop, pack = VRFW.menu_loop.find(move, chara)
    local clip = loop or stand
    local kit = kit_of(kind, hdl)
    local dress = kit ~= nil and (kit.uniform .. ":" .. kit.flags) or "own"
    return { key = tostring(chara) .. ":" .. tostring(clip) .. ":" .. dress,
      chara = chara, clip = clip, pack = pack, stand = stand, speed = kind.speed, bounds = bounds, kit = kit,
      ground = kind.stands == "ground",
      look = kind.look == true and look_of(move, hdl) or nil }, kind
  end

  --- The look on the shown model ([model.look]; owner 2026-12-06, option B1: the awakening's coloured flames, no body
  --- layer): { trigger, slot, effects = { { effect, bone } }, waiting = true while its effects load, playing = handles }
  --- or nil. Only the focused model wears it; K.loaded holds the effects loaded (only the focused look's stay).
  K.look = nil
  K.loaded = {}

  local function effect_command(cmd, ...)
    local ok, a, b = pcall(funcLuaEffectCommand, cmd, ...)
    if ok then
      return a, b
    end
    return nil
  end

  -- The effects and bones of trigger `trigger` (CMND_VRFW_CHARA_TRIGGER_EFFECTS), read once per trigger.
  local look_effects = {}
  local function effects_of(trigger)
    local known = look_effects[trigger]
    if known ~= nil then
      return known
    end
    local r = table.pack(VRFW.host.command(C.LOOK_EFFECTS, trigger))
    local list, n = {}, tonumber(r[1]) or 0
    for i = 1, n do
      local effect, bone = r[2 * i], r[2 * i + 1]
      if type(effect) == "number" and effect ~= 0 then
        list[#list + 1] = { effect = VRFW.ids.unsigned(effect), bone = VRFW.ids.unsigned(tonumber(bone) or 0) }
      end
    end
    look_effects[trigger] = list
    log("look", string.format("%08X", trigger), #list, "effect(s)")
    return list
  end

  -- Stops the effects of the shown look (before its model hides, is reused or goes).
  local function look_stop()
    local L = K.look
    K.look = nil
    if L == nil then
      return
    end
    for _, h in ipairs(L.playing) do
      effect_command(VRFW.commands.EFFECT_STOP, h)
    end
  end

  -- Unloads the loaded effects `keep` does not name (nil: all of them); called only after look_stop.
  local function look_unload(keep)
    for effect in pairs(K.loaded) do
      if keep == nil or not keep[effect] then
        pcall(funcLuaCommand, C.UNLOAD_EFFECT, effect)
        K.loaded[effect] = nil
      end
    end
  end

  -- Starts the look of the focused model `f` once it shows at full size: its effects loaded (the previous look's
  -- unloaded), then played and hung on the model (step_look).
  local function look_start(f)
    look_stop()
    local trigger = f.want.look
    if trigger == nil or f.slot == nil then
      return
    end
    local effects, keep = effects_of(trigger), {}
    for _, e in ipairs(effects) do
      keep[e.effect] = true
    end
    look_unload(keep)
    for effect in pairs(keep) do
      if not K.loaded[effect] then
        pcall(funcLuaCommand, C.LOAD_EFFECT, effect)
        K.loaded[effect] = true
      end
    end
    K.look = { trigger = trigger, slot = f.slot, effects = effects, waiting = #effects > 0, playing = {} }
  end

  -- Plays the look's effects on its model once they are loaded: each hung on its bone of the model's scene object.
  -- The crc of effect section `name` ([model.look] sections), 0 for "" (none).
  local LOOP = G.look.sections
  local function section(name)
    return name ~= "" and VRFW.crc32(name) or 0
  end

  local function step_look()
    local L = K.look
    if L == nil or not L.waiting then
      return
    end
    for _, e in ipairs(L.effects) do
      local ok, loading = pcall(funcLuaCommand, C.EFFECT_LOADING, G.look.loading_kind, e.effect)
      if ok and loading == true then
        return
      end
    end
    L.waiting = false
    local handle = funcLuaMenuCommand(VRFW.commands.MODEL_HANDLE, L.slot.layer, 0, 0)
    local found, object = VRFW.host.command(VRFW.commands.MODEL_OBJECT, type(handle) == "number" and handle or 0)
    if found ~= true or type(object) ~= "number" then
      return log("look: no scene object", string.format("%08X", L.trigger))
    end
    local scale = G.look.scale_with_model and (L.slot.scale or 1) or 1
    for _, e in ipairs(L.effects) do
      local h = effect_command(VRFW.commands.EFFECT_PLAY, e.effect, 0, 0, 0)
      if type(h) == "number" and h ~= 0 then
        L.playing[#L.playing + 1] = h
        effect_command(VRFW.commands.EFFECT_ATTACH, h, object, e.bone ~= 0 and e.bone or VRFW.crc32(G.look.root_bone))
        effect_command(C.EFFECT_SCALE, h, scale, scale, scale)
        effect_command(VRFW.commands.EFFECT_SECTIONS, h, section(LOOP.first), section(LOOP.loop),
          section(LOOP.last), LOOP.mode)
      else
        log("look: not played", string.format("%08X", e.effect))
      end
    end
    log("look shown", string.format("%08X", L.trigger), #L.playing, "of", #L.effects)
  end

  -- The cache slot holding or building the model `key`, or nil.
  local function slot_of(key)
    for _, slot in ipairs(K.slots) do
      if slot.want ~= nil and slot.want.key == key then
        return slot
      end
    end
    return nil
  end

  -- True while a slot's model builds, loads or is freed (one at a time: retail never loads two menu models at once here).
  local function loading()
    for _, slot in ipairs(K.slots) do
      if slot.model ~= nil and not slot.model.idle() then
        return true
      end
    end
    return false
  end

  -- A slot for a new model: a free one, else the least recently shown one outside the window (not the focused one).
  local function free_slot()
    local best
    for _, slot in ipairs(K.slots) do
      if slot.want == nil then
        return slot
      end
      local mine = K.focused ~= nil and K.focused.slot == slot
      if not mine and not K.window[slot.want.key] and (best == nil or slot.used < best.used) then
        best = slot
      end
    end
    return best
  end

  -- Starts building `want` in `slot` (hidden when `hidden`): the layer opened once, the model parked out of the camera.
  local function build(slot, want, hidden)
    if slot.model == nil then
      funcLuaMenuCommand(C.OPEN, slot.layer, 0)
      slot.model = VRFW.chara_model.new(slot.layer, { log = log, logs = MODEL_LOG_LINES })
    elseif slot.want ~= nil and slot.want.key ~= want.key then
      log("evict", slot.want.key, "for", want.key)
    end
    slot.want = want
    funcLuaMenuCommand(C.POS, slot.layer, 0, G.park[1], G.park[2], G.park[3], 0)
    slot.model.show_chara(want.chara, want.clip, want.pack, want.stand, want.speed, hidden, want.kit)
    log(hidden and "preload" or "build", want.key)
  end

  -- Hides the shown model (its build, if any, goes on hidden); the cache keeps it.
  local function conceal()
    look_stop()
    local f = K.focused
    K.focused = nil
    if f ~= nil and f.slot ~= nil and f.slot.model ~= nil then
      f.slot.model.conceal()
    end
  end

  --- Drops the model: nothing is shown and nothing preloads (the cache keeps its models).
  function K.drop()
    conceal()
    VRFW.focus.show_kind(OWNER, nil)
    K.queue, K.window = {}, {}
  end

  --- True when the focused keshin has an armour Y can show; `on` = its armour shows now.
  function K.has_armour(on)
    local a = K.armour
    return a ~= nil and a.armour ~= nil and K.focused ~= nil and a.on == on
  end

  --- Y on the Keshin tab: the focused keshin's armour instead of the keshin, or back; the guide names the other.
  function K.toggle_armour()
    local a = K.armour
    if a == nil or a.armour == nil or K.focused == nil then
      return
    end
    a.on = not a.on
    K.focus(a.move, K.aim(a.move))
    if type(UpdateButtonGuide) == "function" then
      pcall(UpdateButtonGuide)
    end
  end

  --- Frees every model (the screen goes).
  function K.free()
    K.drop()
    look_unload(nil)
    K.captain, K.uniform, K.armour = nil, nil, nil
    for _, slot in ipairs(K.slots) do
      slot.want = nil
      if slot.model ~= nil then
        slot.model.release()
      end
    end
  end

  -- The moves of the rows just above and below the row of move `move` (by the rows' screen y), nearest first.
  local function neighbours_of(move)
    local at, ys = nil, {}
    for instance, row_move in pairs(K.rows) do
      local _, y = funcLuaMenuCommand(VRFW.commands.LAYER_GLOBAL_POSITION, C.ROW, instance)
      y = tonumber(y)
      if y ~= nil then
        ys[instance] = y
        if row_move == move then
          at = y
        end
      end
    end
    if at == nil then
      return {}
    end
    local above, below
    for instance, y in pairs(ys) do
      local d = y - at
      if d ~= 0 and math.abs(d) <= G.neighbour_reach then
        if d < 0 and (above == nil or d > above.d) then
          above = { d = d, move = K.rows[instance] }
        elseif d > 0 and (below == nil or d < below.d) then
          below = { d = d, move = K.rows[instance] }
        end
      end
    end
    local out = {}
    for _, n in ipairs({ below, above }) do
      if n ~= nil and n.move ~= move then
        out[#out + 1] = n.move
      end
    end
    return out
  end

  -- The model move `move` shows (want_of) and its kind, nil off the aura tabs; on the pickers no model, the kind alone
  -- (the card takes its tab's place); the screen's focus kind
  -- follows it (VRFW.focus.show_kind: «model» while the focused row has a model), so the input actions of this screen
  -- that share a button take the press by what is focused: the model viewer on a model, the technique preview on a row.
  local function aim(move)
    local want, kind = nil, nil
    local id = type(move) == "number" and VRFW.ids.unsigned(move) or 0
    -- a new row: its keshin's armour read once, its keshin shown
    if K.armour == nil or K.armour.move ~= id then
      local tab = id ~= 0 and not picking() and kind_of(move) or nil
      K.armour = tab ~= nil and tab == ARMOUR_KIND and armour_of(id) or { move = id }
    end
    local armour = K.armour.armour ~= nil and K.armour or nil
    if id ~= 0 and picking() then
      kind = not VictoryRoadDeluxe.skill_card.retail(id) and kind_of(move) or nil
    elseif id ~= 0 then
      want, kind = want_of(move, armour ~= nil and armour.on and armour or nil)
      kind = kind ~= nil and armour ~= nil and armour.on and ARMOUR_KIND or kind
    end
    VRFW.focus.show_kind(OWNER, want ~= nil and "model" or nil)
    return want, kind
  end
  K.aim = aim

  --- The card shows move `move`: its model shows (at once when cached, else after G.settle_steps), its neighbours'
  --- models are queued for preloading; the card goes to the bottom for every move of a listed kind (its tab's layout),
  --- shown model or not. `want`, `kind`: aim's answer for `move`.
  function K.focus(move, want, kind)
    VictoryRoadDeluxe.skill_card.set_low(kind ~= nil)
    if want == nil then
      return K.drop()
    end
    local f = K.focused
    if f ~= nil and f.key == want.key then
      -- the same model with another look (two awakenings on one player): the look changes, the model stays
      if f.want.look ~= want.look then
        look_stop()
        f.want = want
        if f.placed and not f.reveal then
          look_start(f)
        end
      end
      return
    end
    conceal()
    K.window = { [want.key] = true }
    K.queue = {}
    -- the focused keshin's other model (its armour or the keshin) first, so Y shows it at once
    if armour ~= nil then
      local other = want_of(move, (not armour.on) and armour or nil)
      if other ~= nil and not K.window[other.key] then
        K.window[other.key] = true
        K.queue[#K.queue + 1] = other
      end
    end
    for _, n in ipairs(neighbours_of(VRFW.ids.unsigned(move))) do
      local w = want_of(n)
      if w ~= nil and not K.window[w.key] then
        K.window[w.key] = true
        K.queue[#K.queue + 1] = w
      end
    end
    local slot = slot_of(want.key)
    -- a cached model shows at once; another waits for the focus to rest
    K.focused = { key = want.key, want = want, slot = slot, wait = slot ~= nil and 0 or G.settle_steps,
      placed = false, reveal = false }
    if slot ~= nil then
      log("cached", want.key, slot.model.ready and "ready" or "building")
    end
  end

  --- True while a model settles, builds, loads its pack, waits to be placed, is revealed, preloads or is freed.
  function K.busy()
    local f = K.focused
    if f ~= nil and (f.wait > 0 or not f.placed or f.reveal) then
      return true
    end
    if K.look ~= nil and K.look.waiting then
      return true
    end
    return loading() or K.queue[1] ~= nil
  end

  -- The focused model: its build once the focus rested and no other model loads, then, once it is ready (built shown,
  -- or cached hidden), shown and placed as a dot, full size the step after (a cached model's first frame on screen is
  -- the dot too, not its last place).
  local function step_focused(f)
    if f.wait > 0 then
      f.wait = f.wait - 1
      return
    end
    if f.slot == nil then
      if loading() then
        return
      end
      local slot = free_slot()
      if slot == nil then
        return
      end
      f.slot = slot
      build(slot, f.want, false)
      return
    end
    local model = f.slot.model
    if f.reveal then
      f.reveal = false
      place(f.slot, f.want, 1)
      look_start(f)
    elseif not f.placed and model.pend == nil then
      f.placed = true
      if model.pid == f.want.chara and model.ok() and model.ready then
        clock = clock + 1
        f.slot.used = clock
        place(f.slot, f.want, G.reveal_scale)
        model.reveal()
        f.reveal = true
      else
        log("not built", f.key)
      end
    end
  end

  -- The next neighbour model to preload, once the focused model shows and nothing loads.
  local function step_queue()
    local f = K.focused
    if (f ~= nil and (not f.placed or f.reveal)) or loading() then
      return
    end
    local w = table.remove(K.queue, 1)
    if w == nil or slot_of(w.key) ~= nil then
      return
    end
    local slot = free_slot()
    if slot ~= nil then
      build(slot, w, true)
    end
  end

  -- One Step: every model view, the focused model, the preloads.
  local function step()
    for _, slot in ipairs(K.slots) do
      if slot.model ~= nil then
        slot.model.step()
      end
    end
    local f = K.focused
    if f ~= nil then
      step_focused(f)
    end
    step_look()
    step_queue()
  end

  -- The list holds no row (an empty tab or filter): no card fill follows, so the model goes and the card goes back.
  local function drop_when_empty()
    local rows = VRFW.host.menu_command(VRFW.commands.LIST_COUNT, C.LIST)
    if type(rows) ~= "number" or rows <= 0 then
      K.drop()
      VictoryRoadDeluxe.skill_card.set_low(false)
    end
  end

  -- each row the list draws records its move (a row memo skips unchanged rows, and this with them)
  VRFW.host.on("ability_list_menu", "UpdateListItem", { id = "VictoryRoadDeluxe.keshin_model_rows", phase = "after",
    fn = function(_, layer, instance, inventory)
      if layer == C.ROW and type(instance) == "number" then
        local move = VRFW.host.command(VRFW.commands.ITEM_TO_SKILL, inventory)
        K.rows[instance] = type(move) == "number" and VRFW.ids.unsigned(move) or nil
      end
    end })

  VRFW.host.wrap("UpdateSkillDetailWindow", function(game_detail)
    return function(move, ...)
      -- the focus kind before the game fills the card: the button guide the fill sets reads it
      local want, kind = aim(move)
      local r = table.pack(game_detail(move, ...))
      K.focus(move, want, kind)
      return table.unpack(r, 1, r.n)
    end
  end)

  VRFW.host.wrap("OnChangeFocus", function(game_focus)
    return function(layer, ...)
      local r = table.pack(game_focus(layer, ...))
      if layer == C.TAB_ITEM then
        drop_when_empty()
      end
      return table.unpack(r, 1, r.n)
    end
  end)

  VRFW.host.wrap("OnAfterReceiveFilterParam", function(game_filter)
    return function(...)
      local r = table.pack(game_filter(...))
      drop_when_empty()
      return table.unpack(r, 1, r.n)
    end
  end)

  VRFW.host.wrap("OnBack", function(game_back)
    return function(...)
      K.free()
      VictoryRoadDeluxe.skill_card.set_low(false)
      return game_back(...)
    end
  end)

  -- Y on the Keshin tab ([model.armour]): its input row's function
  local ARMOUR_FUNCTION = VRFW.crc32(ARMOUR["function"])
  VRFW.host.wrap("OnFunction", function(game_function)
    return function(id, ...)
      if id == ARMOUR_FUNCTION then
        local ok, err = pcall(K.toggle_armour)
        if not ok then
          log("armour toggle failed:", tostring(err))
        end
        return
      end
      if game_function ~= nil then
        return game_function(id, ...)
      end
    end
  end)

  -- its guide entry, «Ver armadura» while the keshin shows and «Ver keshin» while the armour does, only for a keshin
  -- with an armour (the guide is set by the screen after the card fill; Y sets it again)
  if VRFW.footer_prompts ~= nil then
    local stem = VRFW.host.stem()
    for i, on in ipairs({ false, true }) do
      VRFW.footer_prompts.add({
        name = "VictoryRoadDeluxe.KeshinArmour." .. i,
        menu = stem,
        text = VRFW.crc32(ARMOUR.guide[i]),
        icon = VRFW.crc32(ARMOUR.glyph),
        command = VRFW.crc32(ARMOUR.command),
        order = ARMOUR.order,
        when = function()
          return K.has_armour(on)
        end,
      })
    end
    VRFW.footer_prompts.attach(stem, "UpdateButtonGuide")
  end

  -- frame-calls: steps the models only while K.busy() (a settle count, a build, a pack load, a reveal, a preload, a
  -- release); idle frames call nothing
  VRFW.host.wrap("Step", function(game_step)
    return function(...)
      if K.busy() then
        local ok, err = pcall(step)
        if not ok then
          log("step failed:", tostring(err))
          look_stop()
          K.focused, K.queue = nil, {}
          VRFW.focus.show_kind(OWNER, nil)
        end
      end
      if game_step ~= nil then
        return game_step(...)
      end
    end
  end)
end
