-- ability_list_menu: the focused aura of the «Habilidades» aura tabs stands as a 3D model in the middle, right of the
-- narrow list (aura_list_layout.lua), framed by one rule ([model.frame]: feet on the screen's bottom edge, as big as fits
-- without covering the card); the move card goes to the bottom on those tabs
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
-- step can hide it) is out of sight, and it shows first at [model] reveal_scale (a dot) for `reveal_steps`
-- steps, so the frame that evaluates its first pose is not the frame it shows at full size.
-- The Keshin tab's armour (owner 2026-12-07, [model.armour]): Y (an input row, taken in OnFunction) shows the
-- focused keshin's armour instead of the keshin and back: the armour its carrier wears for it, else its first one
-- (CMND_VICTORYROADDELUXE_KESHIN_ARMOUR, scripts VM), its armoured variant card standing as a miximax player does; a
-- new row shows its keshin again; a keshin without armour has no guide entry and Y does nothing. The focused keshin's
-- other model preloads first. On the skill board's Keshin picker (owner 2026-12-09, «el modelo de armadura debe salir
-- con el personaje que estás viendo») a keshin shows first as the picked-for player wearing that keshin's armour, the
-- armour a match puts on him for it (CMND_VRFW_FORM_MODEL(card, armour form, keshin): his own model with the armour's
-- clothes; no armour for him: the player as he is, in the team's kit); Y shows the keshin alone and back.
-- The Mix-Max and Mode change tabs: the move's own character, or its users already turned; L2 / R2 (the «Familia»
-- section's input rows, free on these tabs) turn through them (skill_users.lua).
-- Event-driven: the card fill (UpdateSkillDetailWindow) asks for the focused move's model (a cached one shows at once,
-- another after [model] settle_seconds), a row draw records its move, a tab, filter or sort that leaves the list empty
-- hides the model, the screen's Back frees them all; Step works only while a model settles, builds, loads its pack, is
-- revealed, preloads or is freed. The skill board's Spirit / Mix pickers show the same models (an awakening on the
-- picked-for player). No engine call while the chunk loads.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.keshin_skill_model = VictoryRoadDeluxe.keshin_skill_model or {}
--@lib vrfw_menu_kit.lua#CharaModel
do
  local K = VictoryRoadDeluxe.keshin_skill_model
  local G = @MODEL@
  local W = VictoryRoadDeluxe.skill_screen
  local OWNER = "VictoryRoadDeluxe.keshin_skill_model"   -- its name for VRFW.focus.show_kind
  local C = {
    LIST = W.list,
    ROW = W.row,
    TAB_ITEM = W.tab,
    OPEN = @crc:CMND_OPEN_LAYER@,
    BOUNDS = @crc:CMND_VRFW_MODEL_BOUNDS@,           -- (chara) -> found, lower x y z, upper x y z (metres)
    CLIP_BOUNDS = @crc:CMND_VRFW_MODEL_CLIP_BOUNDS@, -- (chara, pack, clip, low %, high %) -> found, lowest y, highest y,
                                                     -- x low, x high, z low, z high, frames' low and high percentiles
    CLIP_BAND = @crc:CMND_VRFW_MODEL_CLIP_BAND@,     -- (chara, pack, clip, band) -> bands, x low, x high, z low, z high
    CLIP_READY = @crc:CMND_VRFW_MODEL_CLIP_BOUNDS_READY@,  -- (chara, pack, clip) -> true once the two above answer cached
    ALPHA = VRFW.commands.SET_LAYER_MODEL_ALPHA,     -- (layer, instance, 0, alpha)
    PLAY = VRFW.commands.SCN_CHARA_SET_MOTION,       -- (model handle, clip)
    IS_PLAYING = VRFW.commands.GET_IS_PLAY_MOTION,   -- (object, clip) -> playing
    OBJECT_OF = 117654406,                           -- (model handle) -> ok, the character's scene object
    SCALE = @crc:CMND_SET_SCALE_OBJECT@,             -- (model handle, x, y, z)
    POS = @crc:CMND_SET_CHARA_MODEL_POS@,            -- (layer, instance, x, y, z, slot)
    HEIGHT = VRFW.commands.MODEL_HEIGHT,             -- (model handle) -> a built character's height in metres
    SE = @crc:CMND_SND_PLAY_SE@,
    SE_PAGE = @crc:sy0027@,                          -- the retail detail page switch
    HOLDER = @crc:CMND_VICTORYROADDELUXE_SLOT_HOLDER@,  -- (move) -> the character of the player carrying it, his card handle
    ARMOUR = @crc:CMND_VICTORYROADDELUXE_KESHIN_ARMOUR@,  -- (keshin move) -> armour move, its variant card (0: none)
    FORM_MODEL = @crc:CMND_VRFW_FORM_MODEL@,         -- (card handle, form, keshin move) -> the form's model id (0: none)
    FORM_CLEAR = @crc:CMND_VRFW_FORM_CLEAR@,         -- () the form model pick dropped
    LOOK = @crc:CMND_VRFW_AWAKENING_LOOK@,           -- (awakening, element) -> the character effect trigger it shows (0: none)
    LOOK_EFFECTS = @crc:CMND_VRFW_CHARA_TRIGGER_EFFECTS@,  -- (trigger) -> n, then each effect
    MODEL_LOOK = @crc:CMND_VRFW_MODEL_LOOK@,         -- (model handle, trigger, group) -> worn (trigger 0: taken off)
    AURA_TEXTURES = @crc:CMND_VRFW_AURA_TEXTURES@,   -- (1 / 0): the body aura textures loaded / given back
    LOAD_EFFECT = @crc:CMND_LOAD_EFFECT@,            -- (effect)
    UNLOAD_EFFECT = @crc:CMND_UNLOAD_EFFECT@,        -- (effect)
    EFFECT_LOADING = @crc:CMND_IS_LOADING_EFFECT@,   -- (kind, effect) -> true while it loads
  }
  local USERS = VictoryRoadDeluxe.skill_users
  local INFO = VictoryRoadDeluxe.skill_info
  -- aura move -> the highest point (metres) its model's box is framed to ([model] fit)
  local FIT_TOP = {}
  for _, fit in ipairs(G.fit) do
    for _, aura in ipairs(fit.auras) do
      FIT_TOP[VRFW.crc32(aura)] = fit.top
    end
  end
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
    -- a model's `placed` line (once per built model) is kept past the cap: the framing is judged from it
    if (logs >= LOG_LINES and parts[1] ~= "placed") or said[line] then
      return
    end
    said[line] = true
    logs = logs + 1
    logger = logger or VRFW.logger.new("VictoryRoadDeluxe keshin_skill_model")
    logger(...)
  end

  -- The card handle of the player the skill board's picker picks for (VictoryRoadDeluxe.board_pick), 0 off the picker.
  local function picked_for()
    local pick = VictoryRoadDeluxe.board_pick
    if type(pick) ~= "table" or (pick.slot or 0) == 0 or type(pick.chara) ~= "number" then
      return 0
    end
    return pick.chara
  end
  --- The card handle of the player the skill board's picker picks for, 0 on the «Habilidades» screen.
  K.picked_for = picked_for

  -- The [model.kinds] entry whose retail aura-type test holds for move `move`, or nil.
  local function kind_of(move)
    local aura = INFO.aura(move)
    if aura == nil then
      return nil
    end
    for _, kind in pairs(G.kinds) do
      if INFO.passes(kind.test, aura) then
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

  -- The active 11-a-side team of the VS set (VRFW.team.active: set, captain handle, uniform), read once per opening
  -- of the screen; false when no set is active.
  local function active_team()
    if K.team == nil then
      K.team = VRFW.team.active(0) or false
      log("active team", K.team and VRFW.ids.unsigned(K.team.captain_handle or 0) or "none",
        K.team and VRFW.ids.unsigned(K.team.uniform or 0) or "")
    end
    return K.team
  end

  -- The card handle of the active team's captain, else of its first player (VRFW.team.captain), 0 when there is none.
  local function captain()
    local team = active_team()
    return team and team.captain_handle or 0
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

  -- The player who carries move `move` on a kind that shows its holder, and his card handle: the one the skill board's
  -- picker picks for, else the one whose Spirit or Mix slot carries it, else (kind.fallback "captain") the active team's
  -- captain or first player.
  local function carrier_of(kind, move)
    local hdl = picked_for()
    if hdl ~= 0 then
      return chara_of_card(hdl), hdl
    end
    local chara, card = VRFW.host.command(C.HOLDER, move)
    if (type(chara) ~= "number" or chara == 0) and kind.fallback == "captain" then
      card = captain()
      chara = card ~= 0 and chara_of_card(card) or 0
    end
    return chara, card
  end

  -- The character move `move` of kind `kind` shows and the card handle of that player (0 when not known), or nil: by
  -- kind.shows, "own" (the default) the aura's character, "users" that character or a user of the move already turned
  -- (skill_users.lua: the one L2 / R2 chose), "holder" its carrier, or the chosen user already turned when the move is
  -- for a list of players (Spirit Miximax).
  local function chara_of(kind, move)
    local chara, hdl = nil, 0
    if kind.shows == "holder" then
      chara = USERS.shown(move, nil)
      if chara == nil then
        chara, hdl = carrier_of(kind, move)
      end
    else
      chara = INFO.get(move, INFO.FIELD.chara)
      if kind.shows == "users" then
        chara = USERS.shown(move, chara)
      end
    end
    if type(chara) ~= "number" or chara == 0 then
      return nil
    end
    hdl = type(hdl) == "number" and hdl or 0
    return chara, hdl
  end

  --- The card handle of the player move `move`'s model shows (its [model.kinds] entry: the picker's player, the slot
  --- holder or the captain), 0 when none or the move shows its own character.
  function K.card_of(move)
    local kind = type(move) == "number" and move ~= 0 and kind_of(move) or nil
    if kind == nil then
      return 0
    end
    local _, hdl = chara_of(kind, move)
    return type(hdl) == "number" and hdl or 0
  end

  -- The active team's kit (its uniform), 0 when there is no active team or no kit.
  local function team_uniform()
    local team = active_team()
    return team and team.uniform or 0
  end

  -- The kit player card `hdl` wears on a kind with `kit = "team"`, as the player page dresses him: the active team's
  -- uniform, the keeper shirt for a keeper, the captain's band; his default clothes without a team kit. `hdl` goes
  -- with it, so his worn outfit or card look wins (VRFW.chara_model show_chara). A player of a move's list (no card) wears
  -- the plain uniform.
  local function kit_of(kind, hdl)
    if kind.kit ~= "team" then
      return nil
    end
    local uniform = team_uniform()
    if hdl == 0 then
      return uniform ~= 0 and { uniform = uniform, flags = 0 } or nil
    end
    if uniform == 0 then
      return { uniform = 0, flags = 0, hdl = hdl }
    end
    local T, flags = G.team, 0
    local set = active_team().set
    -- a starter wears the keeper shirt when his place is the formation's goalkeeper place; anyone else by best position
    local keeper = type(set) == "number" and VRFW.team_starter_keeper(set, hdl) or nil
    if keeper == nil then
      local best = rawget(_ENV, "GetSoccerCharaBestPositionTypeByStHdl")
      if type(best) == "function" then
        local ok, position = pcall(best, hdl)
        keeper = ok and position == T.keeper_position
      end
    end
    if keeper then
      flags = flags + T.keeper_flag
    end
    local ok, is = VRFW.host.command(VRFW.team.TEAM_SET_INFO, set, 0, VRFW.team.IS_CAPTAIN, hdl)
    if ok == true and is == true then
      flags = flags + T.captain_flag
    end
    return { uniform = uniform, flags = flags, hdl = hdl }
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

  -- The shape the shown model fills (model space, metres): { low, high (y), bands = { { y0, y1, x0, x1, z0, z1 } },
  -- whole = { lowest, highest } } and true when it is its menu loop's (CMND_VRFW_MODEL_CLIP_BOUNDS and its height bands
  -- CMND_VRFW_MODEL_CLIP_BAND, computed once per model in Rust), else its file bounds' heights with no band (its rest
  -- pose, a T-pose for many keshins: its width is not what shows) and false. Its low and high are the heights it shows
  -- most of the loop ([model.frame] body: percentiles of each frame's lowest and highest point), not the extremes of
  -- every frame: a model that bobs, or swings a weapon up for a few frames, would else stand small and float (owner
  -- 2026-12-08, «Juez está perfecto pero algunos … no»); the bands are cut to them. A [model] fit `top` caps the shape:
  -- a prop the loop throws up passes under the header.
  -- Every height is taken from where the game stands the model: a model file whose lowest point is above its origin (a
  -- floating keshin, Evera k000800: its mesh from 1.90 m) is drawn that much lower, its file bottom on the ground (owner
  -- 2026-12-08, «Evera se ve relativamente pequeño aún»: framed by its own heights it stood about 2 m low, its body off
  -- the bottom edge and its horns far under the card); a file bottom at or under the origin changes nothing (Argentia,
  -- its file from -2.30 m, stands where its heights say).
  local function shape_of(model, want, b)
    local ground = math.max(0, b[2])
    local function grounded(shape, played)
      shape.low, shape.high = shape.low - ground, shape.high - ground
      for _, band in ipairs(shape.bands) do
        band[1], band[2] = band[1] - ground, band[2] - ground
      end
      if shape.whole ~= nil then
        shape.whole = { shape.whole[1] - ground, shape.whole[2] - ground }
      end
      shape.ground = ground
      return shape, played
    end
    if want.pack ~= nil and model.clip == want.clip then
      local found, low, high, _, _, _, _, body_low, body_high = VRFW.host.command(C.CLIP_BOUNDS, want.chara, want.pack,
        want.clip, G.frame.body[1], G.frame.body[2])
      if found == true and type(high) == "number" and high > low then
        local bottom = type(body_low) == "number" and body_low >= low and body_low or low
        local top = type(body_high) == "number" and body_high > bottom and math.min(body_high, high) or high
        top = want.top ~= nil and math.min(top, want.top) or top
        local shape, count, slice = { low = bottom, high = top, bands = {}, whole = { low, high } }, 1, 0
        local i = 1
        while i <= count do
          local n, x0, x1, z0, z1 = VRFW.host.command(C.CLIP_BAND, want.chara, want.pack, want.clip, i)
          if type(n) ~= "number" or n < 1 or type(z1) ~= "number" then
            return grounded({ low = b[2], high = b[5], bands = {} }, false)
          end
          count, slice = n, (high - low) / n
          local y0, y1 = math.max(low + (i - 1) * slice, bottom), math.min(low + i * slice, top)
          if x0 <= x1 and y0 < y1 then
            shape.bands[#shape.bands + 1] = { y0, y1, x0, x1, z0, z1 }
          end
          i = i + 1
        end
        return grounded(shape, true)
      end
    end
    return grounded({ low = b[2], high = b[5], bands = {} }, false)
  end

  -- The model layer's camera ([model] camera): screen x and y of model point (x, y, z) at scale `s`, the model placed at
  -- (X, Y, 0).
  local CAM = G.camera
  local FOCAL = CAM.px_per_metre * CAM.distance
  local function depth(s, z)
    return CAM.distance - s * z
  end
  local function screen_y(s, Y, y, z)
    return CAM.screen_centre[2] - FOCAL * (Y + s * y - CAM.eye_height) / depth(s, z)
  end

  -- The model's height on screen at scale `s` with its lowest point on [model.frame] bottom: its place's Y, and whether
  -- its top stays under [model.frame] top. The lowest point's nearest z is the one lowest on screen.
  local function stand(s, shape)
    local first = shape.bands[1]
    local near = first ~= nil and math.max(first[5], first[6]) or 0
    local Y = CAM.eye_height - s * shape.low - (G.frame.bottom - CAM.screen_centre[2]) * depth(s, near) / FOCAL
    local top = screen_y(s, Y, shape.high, 0)
    for _, band in ipairs(shape.bands) do
      top = math.min(top, screen_y(s, Y, band[2], band[5]), screen_y(s, Y, band[2], band[6]))
    end
    return Y, top >= G.frame.top
  end

  -- The X range (metres) that keeps every band at scale `s` (placed at Y) right of `left` and left of what it must not
  -- cover at its screen height: a [model] avoid rect (its `left` less the frame's gap) whose rows it reaches (gap
  -- around), else the screen's right edge. nil when no X fits.
  local function x_range(s, Y, shape, left)
    local low, high = -math.huge, math.huge
    for _, band in ipairs(shape.bands) do
      local top, bottom = math.huge, -math.huge
      for _, y in ipairs({ band[1], band[2] }) do
        for _, z in ipairs({ band[5], band[6] }) do
          local sy = screen_y(s, Y, y, z)
          top, bottom = math.min(top, sy), math.max(bottom, sy)
        end
      end
      local right = G.frame.right
      for _, rect in ipairs(G.avoid) do
        if bottom > rect.top - G.frame.gap and top < rect.bottom + G.frame.gap then
          right = math.min(right, rect.left - G.frame.gap)
        end
      end
      -- screen x = centre + FOCAL * (X + s x) / depth: each corner bounds X from both sides
      for _, z in ipairs({ band[5], band[6] }) do
        local d = depth(s, z) / FOCAL
        low = math.max(low, (left - CAM.screen_centre[1]) * d - s * band[3])
        high = math.min(high, (right - CAM.screen_centre[1]) * d - s * band[4])
      end
    end
    if low > high then
      return nil
    end
    return low, high
  end

  -- The fit of `want`'s model (owner 2026-12-08, one rule for every model): its lowest point on the screen's bottom
  -- edge ([model.frame] bottom, the button guide draws over it), as big as its height fits up to [model.frame] top
  -- (owner 2026-12-08, «Puntas detrás de cajas»: wide wings or capes never shrink it; the model draws in the 3D pass,
  -- under every 2D layer, so what passes the list or the boxes goes behind them), its body (x 0) at [model.frame]
  -- centre, moved sideways only while every band can stay clear of the list and the card ([model] avoid) at that
  -- scale. The largest scale under the top is searched once per model (bisection, [model.frame] steps), kept on `want`.
  local function fit_of(slot, want, b)
    if want.fit ~= nil then
      return want.fit
    end
    local shape, played = shape_of(slot.model, want, b)
    local left = VictoryRoadDeluxe.aura_list_layout.right_edge() + G.frame.gap
    local prefer = (G.frame.centre - CAM.screen_centre[1]) * CAM.distance / FOCAL
    local tall = math.max(shape.high - shape.low, 0.01)
    local lo, hi = 0, 2 * (G.frame.bottom - G.frame.top) / (tall * CAM.px_per_metre)
    local best = nil
    for _ = 1, G.frame.steps do
      local s = (lo + hi) / 2
      local Y, under = stand(s, shape)
      if under then
        local x0, x1 = x_range(s, Y, shape, left)
        local x = x0 ~= nil and math.max(x0, math.min(x1, prefer)) or prefer
        lo, best = s, { scale = s, x = x, y = Y, played = played, shape = shape }
      else
        hi = s
      end
    end
    want.fit = best
    return best
  end

  -- Places the model on its fit (fit_of) at `factor` times its scale.
  local function place(slot, want, factor)
    local b = want.bounds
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
    local fit = fit_of(slot, want, b)
    if fit == nil then
      return log("no fit", VRFW.ids.unsigned(want.chara))
    end
    local scale = fit.scale
    funcLuaCommand(C.SCALE, handle, scale * factor, scale * factor, scale * factor)
    slot.scale = scale * factor
    funcLuaMenuCommand(C.POS, slot.layer, 0, fit.x, fit.y, 0, 0)
    if factor ~= 1 then
      return log("revealing", VRFW.ids.unsigned(want.chara), factor)
    end
    local whole = fit.shape.whole or { fit.shape.low, fit.shape.high }
    log("placed", string.format("%08X %s y %.2f to %.2f m (whole loop %.2f to %.2f, ground %.2f), %d bands: %d px tall, scale %.3f at %.2f, %.2f",
      VRFW.ids.unsigned(want.chara), fit.played and "loop" or "rest", fit.shape.low, fit.shape.high, whole[1], whole[2],
      fit.shape.ground or 0,
      #fit.shape.bands,
      math.floor((fit.shape.high - fit.shape.low) * scale * CAM.px_per_metre + 0.5), scale, fit.x, fit.y))
  end


  --- The cache: one entry per model layer ([model] layers): { layer, model = its VRFW.chara_model (nil until first
  --- used), want = the model it holds or builds (nil: free), used = when it last showed }.
  K.slots = {}
  for i, name in ipairs(G.layers) do
    K.slots[i] = { layer = VRFW.crc32(name), model = nil, want = nil, used = 0 }
  end
  --- The focused move's model: { key, slot, wait = settle steps left, placed, reveal = dot steps left } or nil.
  K.focused = nil
  --- The neighbours' models to preload (wants, nearest first), and the keys of the window (focused + neighbours).
  K.queue, K.window = {}, {}
  --- The list's row instances -> the move each draws (UpdateListItem).
  K.rows = {}
  local clock = 0

  -- The Keshin tab's armour ([model.armour]): the kind whose moves have one, and the focused keshin's other view
  -- { move, armour = its move (nil: none), chara = the character it shows (nil: no other view), on = shown instead of
  -- the keshin }, nil before a fill; on the skill board's picker { move, chara = the picked-for player's character,
  -- wearer = his card handle, player = true, on } (his model in the keshin's armour, shown first).
  local ARMOUR = G.armour
  local ARMOUR_KIND = G.kinds[ARMOUR.kind]
  K.armour = nil
  -- A form model pick of ours is in force (CMND_VRFW_FORM_MODEL): dropped before a build without one and when the
  -- screen goes.
  K.form_on = false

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

  -- The other view of keshin move `move` (unsigned) as K.armour holds it: on the skill board's picker the picked-for
  -- player in its armour, shown first; elsewhere its armour model (armour_of), shown off.
  local function view_of(move)
    local hdl = picked_for()
    if hdl == 0 then
      return armour_of(move)
    end
    local chara = chara_of_card(hdl)
    if chara == 0 then
      return { move = move }
    end
    return { move = move, chara = chara, wearer = hdl, player = true, on = true }
  end

  -- The model move `move` shows: { key, chara, clip, pack, stand, speed, bounds, top, form }, or nil (no model); with
  -- `armour` the focused keshin's other view (K.armour) instead, standing as [model.armour] says: its armour model, or
  -- on the picker the picked-for player built on his armour form for that keshin (`form` = { hdl, spirit }).
  local function want_of(move, armour)
    local kind = type(move) == "number" and move ~= 0 and kind_of(move) or nil
    local chara, hdl = nil, 0
    if kind ~= nil and armour ~= nil and armour.player then
      local kit = kit_of(ARMOUR, armour.wearer)
      local spirit = VRFW.ids.unsigned(move)
      return { key = tostring(armour.chara) .. ":armour " .. tostring(spirit) .. ":" ..
          (kit ~= nil and (kit.uniform .. ":" .. kit.flags) or "own"),
        chara = armour.chara, clip = ARMOUR.body_stand, stand = ARMOUR.body_stand, kit = kit,
        form = { hdl = armour.wearer, spirit = spirit } }, ARMOUR
    elseif kind ~= nil and armour ~= nil then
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
      strict = kind.strict == true,
      top = FIT_TOP[VRFW.ids.unsigned(move)],
      look = kind.look == true and look_of(move, hdl) or nil }, kind
  end

  --- The look on the shown model ([model.look]): { trigger, slot, effects = the trigger's effects, waiting = true
  --- while they load, handle = the model wearing it } or nil. Only the focused model wears it; K.loaded holds the
  --- effects loaded (only the focused look's stay).
  K.look = nil
  K.loaded = {}

  -- The effects of trigger `trigger` (CMND_VRFW_CHARA_TRIGGER_EFFECTS), read once per trigger.
  local look_effects = {}
  local function effects_of(trigger)
    local known = look_effects[trigger]
    if known ~= nil then
      return known
    end
    local r = table.pack(VRFW.host.command(C.LOOK_EFFECTS, trigger))
    local list = {}
    for i = 1, tonumber(r[1]) or 0 do
      if type(r[i + 1]) == "number" then
        list[#list + 1] = VRFW.ids.unsigned(r[i + 1])
      end
    end
    look_effects[trigger] = list
    log("look", string.format("%08X", trigger), #list, "effect(s)")
    return list
  end

  -- Takes the shown look off its model (before the model hides, is reused or goes).
  local function look_stop()
    local L = K.look
    K.look = nil
    if L ~= nil and L.handle ~= nil then
      VRFW.host.command(C.MODEL_LOOK, L.handle, 0)
    end
  end

  -- Unloads the loaded effects `keep` does not name (nil: all of them and the body aura textures); called only after
  -- look_stop.
  local function look_unload(keep)
    for effect in pairs(K.loaded) do
      if keep == nil or not keep[effect] then
        pcall(funcLuaCommand, C.UNLOAD_EFFECT, effect)
        K.loaded[effect] = nil
      end
    end
    if keep == nil then
      VRFW.host.command(C.AURA_TEXTURES, 0)
    end
  end

  -- Starts the look of the focused model `f` once it shows at full size: its effects and the body aura textures loaded
  -- (the previous look's effects unloaded), then worn (step_look).
  local function look_start(f)
    look_stop()
    local trigger = f.want.look
    if trigger == nil or f.slot == nil then
      return
    end
    local effects, keep = effects_of(trigger), {}
    for _, effect in ipairs(effects) do
      keep[effect] = true
    end
    look_unload(keep)
    VRFW.host.command(C.AURA_TEXTURES, 1)
    for effect in pairs(keep) do
      if not K.loaded[effect] then
        pcall(funcLuaCommand, C.LOAD_EFFECT, effect)
        K.loaded[effect] = true
      end
    end
    K.look = { trigger = trigger, slot = f.slot, effects = effects, waiting = true }
  end

  -- The model wears the look once its effects are loaded: the game's own trigger component plays them and the body aura,
  -- placed, turned and sized as on a match player (CMND_VRFW_MODEL_LOOK).
  local function step_look()
    local L = K.look
    if L == nil or not L.waiting then
      return
    end
    for _, effect in ipairs(L.effects) do
      local ok, loading = pcall(funcLuaCommand, C.EFFECT_LOADING, G.look.loading_kind, effect)
      if ok and loading == true then
        return
      end
    end
    L.waiting = false
    local handle = funcLuaMenuCommand(VRFW.commands.MODEL_HANDLE, L.slot.layer, 0, 0)
    local worn = type(handle) == "number" and VRFW.host.command(C.MODEL_LOOK, handle, L.trigger, G.look.group) == true
    L.handle = worn and handle or nil
    log(worn and "look shown" or "look: not worn", string.format("%08X", L.trigger), #L.effects, "effect(s)")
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
    -- a player in a keshin's armour: the framework's form pick for him (in force while his model builds and loads; one
    -- model builds at a time), its model the entry model he is built on; any other build drops a pick of ours
    local model = 0
    if want.form ~= nil then
      local m = VRFW.host.command(C.FORM_MODEL, want.form.hdl, G.armour.form, want.form.spirit)
      model = type(m) == "number" and m or 0
      K.form_on = true
      log("armour form", want.key, model)
    elseif K.form_on then
      VRFW.host.command(C.FORM_CLEAR)
      K.form_on = false
    end
    funcLuaMenuCommand(C.POS, slot.layer, 0, G.park[1], G.park[2], G.park[3], 0)
    slot.model.show_chara(want.chara, want.clip, want.pack, want.stand, want.speed, hidden, want.kit, model)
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

  -- Tells the screen what is focused, a model or a row (VRFW.focus.show_kind), where the model viewer shares its key.
  local function show_kind(kind)
    if W.viewer then
      VRFW.focus.show_kind(OWNER, kind)
    end
  end

  --- Drops the model: nothing is shown and nothing preloads (the cache keeps its models).
  function K.drop()
    conceal()
    show_kind(nil)
    K.queue, K.window = {}, {}
  end

  --- True when the focused keshin has another view Y can show (its armour; on the picker the player in it); `on` = that
  --- view shows now; `player` = the picker's player view (true), the armour model (false), either (nil).
  function K.has_armour(on, player)
    local a = K.armour
    return a ~= nil and a.chara ~= nil and K.focused ~= nil and a.on == on
      and (player == nil or (a.player == true) == player)
  end

  --- Y on the Keshin tab: the focused keshin's other view instead of the keshin, or back; the guide names the other.
  function K.toggle_armour()
    local a = K.armour
    if a == nil or a.chara == nil or K.focused == nil then
      return
    end
    a.on = not a.on
    K.focus(a.move, K.aim(a.move))
    if type(UpdateButtonGuide) == "function" then
      pcall(UpdateButtonGuide, true)
    end
  end

  --- L2 / R2 on a move with users (`dir` -1 / 1): the next model of the move (skill_users.lua: the aura's own
  --- character, then every user already turned), or the one of entry `at` (a click on his face); false when it has no
  --- other, or while the model viewer is open.
  function K.turn_user(dir, at)
    local viewer = VictoryRoadDeluxe.model_viewer
    local move = K.armour ~= nil and K.armour.move or 0
    if move == 0 or (viewer ~= nil and viewer.open ~= nil) then
      return false
    end
    local turned
    if at ~= nil then
      turned = USERS.select(move, at)
    else
      turned = USERS.turn(move, dir)
    end
    if not turned then
      return false
    end
    VRFW.host.command(C.SE, C.SE_PAGE)
    K.focus(move, K.aim(move))
    return true
  end

  --- Frees every model (the screen goes).
  function K.free()
    K.drop()
    look_unload(nil)
    K.team, K.armour = nil, nil
    if K.form_on then
      VRFW.host.command(C.FORM_CLEAR)
      K.form_on = false
    end
    for _, slot in ipairs(K.slots) do
      slot.want = nil
      if slot.model ~= nil then
        slot.model.release()
      end
    end
  end

  --- The other drawn rows of the list by their distance to the row of move `move`, nearest first: { d = its screen y
  --- less the row's, move }; empty when no row shows `move`.
  function K.rows_around(move)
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
    local around = {}
    for instance, y in pairs(ys) do
      if y ~= at then
        around[#around + 1] = { d = y - at, move = K.rows[instance] }
      end
    end
    table.sort(around, function(a, b)
      local da, db = math.abs(a.d), math.abs(b.d)
      if da ~= db then
        return da < db
      end
      return a.d > b.d
    end)
    return around
  end

  -- The moves of the rows just above and below the row of move `move`, the one below first.
  -- A screen whose rows are not «Habilidades»' gives them itself (W.neighbours).
  local function neighbours_of(move)
    if W.neighbours ~= nil then
      return W.neighbours()
    end
    local above, below
    for _, row in ipairs(K.rows_around(move)) do
      if math.abs(row.d) <= G.neighbour_reach then
        if row.d < 0 then
          above = above or row
        else
          below = below or row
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

  -- The model move `move` shows (want_of) and its kind, nil off the aura tabs (the skill board's Spirit / Mix pickers
  -- too, owner 2026-12-08; a Mix create entry keeps its retail card and no model); the screen's focus kind
  -- follows it (VRFW.focus.show_kind: «model» while the focused row has a model), so the input actions of this screen
  -- that share a button take the press by what is focused: the model viewer on a model, the technique preview on a row.
  local function aim(move)
    local want, kind = nil, nil
    local id = type(move) == "number" and VRFW.ids.unsigned(move) or 0
    -- a new row: its keshin's other view read once (the keshin shown first; on the picker the player in its armour)
    if K.armour == nil or K.armour.move ~= id then
      local tab = id ~= 0 and kind_of(move) or nil
      K.armour = tab ~= nil and tab == ARMOUR_KIND and view_of(id) or { move = id }
      local who = 0
      if tab ~= nil and tab.shows == "holder" then
        who = carrier_of(tab, move)
      elseif picked_for() ~= 0 then
        who = chara_of_card(picked_for())
      end
      USERS.focus(move, type(who) == "number" and who or 0)
    end
    local armour = K.armour.chara ~= nil and K.armour or nil
    if id ~= 0 and not VictoryRoadDeluxe.skill_card.retail(id) then
      want, kind = want_of(move, armour ~= nil and armour.on and armour or nil)
      kind = kind ~= nil and armour ~= nil and armour.on and ARMOUR_KIND or kind
    end
    show_kind(want ~= nil and "model" or nil)
    return want, kind
  end
  K.aim = aim

  --- The card shows move `move`: its model shows (at once when cached, else after G.settle_seconds), its neighbours'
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
    -- the focused keshin's other model (its armour, the player in it, or the keshin) first, so Y shows it at once
    local armour = K.armour
    if armour ~= nil and armour.chara ~= nil and armour.move == VRFW.ids.unsigned(move) then
      local other = want_of(move, (not armour.on) and armour or nil)
      if other ~= nil and not K.window[other.key] then
        K.window[other.key] = true
        K.queue[#K.queue + 1] = other
      end
    end
    for _, n in ipairs(neighbours_of(VRFW.ids.unsigned(move))) do
      -- on the picker a keshin neighbour preloads as it will show first: the player in its armour
      local view = picked_for() ~= 0 and kind_of(n) == ARMOUR_KIND and view_of(n) or nil
      local w = want_of(n, view ~= nil and view.on and view or nil)
      if w ~= nil and not K.window[w.key] then
        K.window[w.key] = true
        K.queue[#K.queue + 1] = w
      end
    end
    local slot = slot_of(want.key)
    -- a cached model shows at once; another waits for the focus to rest
    local settle = nil
    if slot == nil then
      settle = VRFW.key_repeat.wait_seconds(G.settle_seconds)
      settle:start()
    end
    K.focused = { key = want.key, want = want, slot = slot, settle = settle, placed = false, reveal = nil }
    if slot ~= nil then
      log("cached", want.key, slot.model.ready and "ready" or "building")
    end
  end

  --- True while a model settles, builds, loads its pack, waits to be placed, is revealed, preloads or is freed.
  function K.busy()
    local f = K.focused
    if f ~= nil and ((f.settle ~= nil and not f.settle:over()) or not f.placed or f.reveal or f.fade ~= nil) then
      return true
    end
    if K.look ~= nil and K.look.waiting then
      return true
    end
    return loading() or K.queue[1] ~= nil
  end

  -- The framework clock (ms), for the fade-in.
  local function clock_ms()
    local ms = VRFW.host.command(VRFW.commands.VRFW_CLOCK_MS)
    return type(ms) == "number" and ms or 0
  end

  -- The model layer's alpha ([model] fade_seconds), sent only when it changes (a strict kind's fade-in; any other model
  -- shows at 1, the layers being shared).
  local function fade(slot, alpha)
    if slot.alpha ~= alpha then
      slot.alpha = alpha
      pcall(funcLuaMenuCommand, C.ALPHA, slot.layer, 0, 0, alpha)
    end
  end

  -- A strict kind's model ([model.kinds] strict, owner 2026-12-08: «nunca la pose por defecto»): true once it plays
  -- its own clip, confirmed on its scene object (CMND_GET_IS_PLAY_MOTION), and its loop's box is in the bounds cache
  -- (CMND_VRFW_MODEL_CLIP_BOUNDS_READY: placing it then computes nothing on the game thread). Until then it stays
  -- hidden; asked once a step only while the focused model waits, for at most [model] play_wait_seconds. The clip is
  -- sent again once, halfway through that wait; a model whose pack failed (the kind's stand plays instead) or whose
  -- clip never confirms stays hidden (logged) and is asked no more: second answer true.
  local function shows_loop(f, model)
    local want = f.want
    if model.clip ~= want.clip then
      if not f.loop_logged then
        f.loop_logged = true
        log("hidden: its loop is not on the model", f.key)
      end
      return false, true
    end
    if want.pack ~= nil and VRFW.host.command(C.CLIP_READY, want.chara, want.pack, want.clip) ~= true then
      if f.box_wait == nil then
        f.box_wait = VRFW.key_repeat.wait_seconds(G.play_wait_seconds)
        f.box_wait:start()
      elseif not f.box_logged and f.box_wait:over() then
        f.box_logged = true
        log("waiting for the loop's box", f.key)
      end
      return false
    end
    if f.play_wait == nil then
      f.play_wait = VRFW.key_repeat.wait_seconds(G.play_wait_seconds)
      f.resend_wait = VRFW.key_repeat.wait_seconds(G.play_wait_seconds / 2)
      f.play_wait:start()
      f.resend_wait:start()
    end
    local handle = funcLuaMenuCommand(VRFW.commands.MODEL_HANDLE, f.slot.layer, 0, 0)
    local playing = false
    if type(handle) == "number" and handle ~= 0 then
      local ok, has, object = pcall(funcLuaCommand, C.OBJECT_OF, handle)
      if ok and has == true and type(object) == "number" and object ~= 0 then
        local done, on = pcall(funcLuaCommand, C.IS_PLAYING, object, want.clip)
        playing = done and on == true
      end
      if not playing and not f.resent and f.resend_wait:over() then
        f.resent = true
        pcall(funcLuaCommand, C.PLAY, handle, want.clip)
        log("clip sent again", f.key)
      end
    end
    if not playing and f.play_wait:over() then
      log("hidden: its clip does not play", f.key)
      return false, true
    end
    return playing, false
  end

  -- The focused model: its build once the focus rested and no other model loads, then, once it is ready (built shown,
  -- or cached hidden), shown and placed as a dot, full size `reveal_steps` steps later (a cached model's first
  -- frame on screen is the dot too, not its last place). A strict kind's model waits hidden until it plays its loop and its box is ready
  -- (shows_loop), then fades in over [model] fade_seconds after its full-size place.
  local function step_focused(f)
    if f.settle ~= nil and not f.settle:over() then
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
    if f.reveal and f.reveal > 1 then
      f.reveal = f.reveal - 1
    elseif f.reveal then
      f.reveal = nil
      place(f.slot, f.want, 1)
      look_start(f)
    elseif f.fade ~= nil then
      f.fade_from = f.fade_from or clock_ms()
      local share = G.fade_seconds > 0 and (clock_ms() - f.fade_from) / (G.fade_seconds * 1000) or 1
      fade(f.slot, math.min(share, 1))
      if share >= 1 then
        f.fade = nil
      end
    elseif not f.placed and model.pend == nil then
      local built = model.pid == f.want.chara and model.ok() and model.ready
      local shows, given_up = true, false
      if built and f.want.strict then
        shows, given_up = shows_loop(f, model)
      end
      if not shows then
        f.placed = given_up
        return
      end
      f.placed = true
      if built then
        clock = clock + 1
        f.slot.used = clock
        fade(f.slot, f.want.strict and 0 or 1)
        f.fade = f.want.strict and 0 or nil
        place(f.slot, f.want, G.reveal_scale)
        model.reveal()
        f.reveal = G.reveal_steps
      else
        log("not built", f.key)
      end
    end
  end

  -- The next neighbour model to preload, once the focused model shows and nothing loads.
  local function step_queue()
    local f = K.focused
    if (f ~= nil and (not f.placed or f.reveal or f.fade ~= nil)) or loading() then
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
      if (id == USERS.PREV or id == USERS.NEXT) and K.turn_user(id == USERS.PREV and -1 or 1) then
        return
      end
      if game_function ~= nil then
        return game_function(id, ...)
      end
    end
  end)

  -- its guide entry, «Ver armadura» while the keshin shows and «Ver keshin» while the armour does, only for a keshin
  -- with an armour; on the skill board's picker «Ver keshin» while the player shows and «Ver jugador» while the keshin
  -- does (the guide is set by the screen after the card fill; Y sets it again)
  if VRFW.footer_prompts ~= nil then
    local stem = VRFW.host.stem()
    for i, view in ipairs({ { on = false, player = false }, { on = true }, { on = false, player = true } }) do
      VRFW.footer_prompts.add({
        name = "VictoryRoadDeluxe.KeshinArmour." .. i,
        menu = stem,
        text = VRFW.crc32(ARMOUR.guide[i]),
        icon = VRFW.crc32(ARMOUR.glyph),
        command = VRFW.crc32(ARMOUR.command),
        order = ARMOUR.order,
        when = function()
          return K.has_armour(view.on, view.player)
        end,
      })
    end
    -- «Usuario» with both keys while L2 / R2 turn through more than one model
    if W.turns_users then
      VRFW.footer_prompts.add({
        name = "VictoryRoadDeluxe.AuraUserTurn",
        menu = stem,
        text = VRFW.crc32("VictoryRoadDeluxe.AuraUserTurn"),
        icon = VRFW.crc32("VictoryRoadDeluxe.AuraUserKeys"),
        order = ARMOUR.order,
        mouse = false,
        when = function()
          return K.focused ~= nil and K.armour ~= nil and USERS.turns(K.armour.move)
        end,
      })
    end
    VRFW.footer_prompts.attach(stem, "UpdateButtonGuide", W.guides)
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
          show_kind(nil)
        end
      end
      if game_step ~= nil then
        return game_step(...)
      end
    end
  end)
end
