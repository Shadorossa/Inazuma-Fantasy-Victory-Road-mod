-- lua_patch.scope: lazy
-- VRFW model cards, game Lua side (every menu VM; script side scripts\model_card.lua; docs/framework/model-card.md).
if VRFW.model_card == nil then
  local MC = {}
  --- Advanced: Namespace: the model card helpers (character and kit cards on menu layers).
  VRFW.model_card = MC

  local CMD = {
    SET_CHARA = VRFW.commands.SET_MODEL_CHARA,          -- (layer, idx, chara, slot)
    KIT = 3290636356,              -- (layer, idx, uniform, motion set number, flags, slot)
    BELONG_KIT = 1701330357,       -- (layer, idx, true): a team's kit, as the team dock's view
    MOTION = VRFW.commands.MODEL_PLAY_MOTION,            -- (layer, idx, clip, 0, 0, 0, 0, slot): the clip of the NEXT build
    PLAY = VRFW.commands.SCN_CHARA_SET_MOTION,           -- funcLuaCommand (model handle, clip): plays it on the built model
    GET_MODEL = VRFW.commands.MODEL_HANDLE,        -- (layer, idx, slot) -> model handle (0 = none)
    COMPLETE = VRFW.commands.MODEL_COMPLETE,         -- (layer, idx, slot) -> the build is complete
    MODEL_VIS = VRFW.commands.MODEL_VISIBLE,        -- funcLuaCommand (model handle, on)
    LOADING = 2475005551,
    OBJECT_OF = 117654406,         -- funcLuaCommand (model handle) -> ok, the character's scene object (0 = not live)
    IS_PLAYING = VRFW.commands.GET_IS_PLAY_MOTION,     -- funcLuaCommand (object, clip) -> the clip plays
    TO_MODEL = VRFW.commands.PARAM_TO_CHARA,          -- funcLuaCommand (chara_param) -> chara
    TURN_CONTROL = VRFW.commands.MODEL_TURN,     -- (layer, idx, on): the right stick turns the model
    ROT = 2463117189,              -- (layer, idx, rx, ry, rz)
  }
  -- the framing of the card's layer (m_menuCameraNameCrc of shop01_01_list_base): eye (0, 2.25, 12.5), target (0, 1.6, 0)
  local FRAMING = 2410683622
  local SETTLE, MAX_FRAMES, FREE_FRAMES = 2, 180, 2
  local SCROLL_MESHES = { "_scr_line01", "_scr_obj01" }
  local KEY = nil
  -- cards covering the screen's background, per backdrop layer (a pool's cards share one cover)
  local COVERS = {}

  --- Internal: model card state per layer.
  MC.layers = {}
  local function HideShopParts(layer, idx)
    for _, mesh in ipairs(SCROLL_MESHES) do VRFW.host.menu_command(VRFW.commands.SET_MESH_VISIBLE, layer, VRFW.crc32(mesh), false, idx or 0) end
  end
  -- the screen's OnSetupLayer wrapped once (again only when the screen defined a new one); called from MC.New (OnInit)
  local function WatchSetup()
    if OnSetupLayer == MC.setup or type(OnSetupLayer) ~= "function" then return end
    local inner = OnSetupLayer
    --- Internal: Runs the card's setup, then hides the shop parts on its layers.
    MC.setup = function(a1, a2, ...)
      local r = table.pack(inner(a1, a2, ...))
      if MC.layers[a1] then HideShopParts(a1, a2) end
      return table.unpack(r, 1, r.n)
    end
    OnSetupLayer = MC.setup
    VRFW.host.record_wrapper(OnSetupLayer, inner)
  end

  local function same(a, b)
    if a == nil or b == nil then return a == b end
    return a.card == b.card and a.team == b.team and a.clips == b.clips and a.static == b.static
      and a.uniform == b.uniform and a.kit_flags == b.kit_flags
  end

  -- two boxes of the same place and size (a screen may pass a new box table every frame)
  local function same_box(a, b)
    if a == nil or b == nil then return a == b end
    return a.x == b.x and a.y == b.y and a.w == b.w and a.h == b.h
  end

  local function FitBox(b, fit, ppm1, centre)
    local m = fit.margin_px or 6
    local top, below, wide = fit.top_m or 2.1, fit.below_m or 0.03, fit.width_m or 1.1
    local bw, bh = math.max(20, (b.w or 450) - 2 * m), math.max(40, (b.h or 742) - 2 * m)
    local d = ppm1 * math.max((top + below) / bh, wide / bw)
    local ppm = ppm1 / d
    local feet = (b.y or 0) + (b.h or 742) - m - below * ppm
    local sx = (b.x or 0) + (b.w or 450) * (centre or 0.5)
    return d, sx, feet
  end

  --- Advanced: A new model card for `spec`.
  function MC.new(spec)
    local K = { spec = spec, want = nil, held = nil, free_frames = 0, covered = false, logs = 0, opened = false,
      visible = true }
    local layer = spec.layer
    local cover_key = spec.backdrop or 0
    -- a card of a pool (MC.pool) shares the cover with the others; a lone card starts it fresh
    if not spec.cover_shared then COVERS[cover_key] = 0 end
    MC.layers[layer] = true
    WatchSetup()

    local function Log(...)
      if spec.log ~= nil and K.logs < 40 then
        K.logs = K.logs + 1
        pcall(spec.log, "model card", ...)
      end
    end

    local function Handle()
      local h = VRFW.host.menu_command(CMD.GET_MODEL, layer, 0, 0)
      return type(h) == "number" and h ~= 0 and h or nil
    end

    local function Visible(on)
      local h = Handle()
      if h then VRFW.host.command(CMD.MODEL_VIS, h, on) end
    end

    -- the screen's background swapped for the background-pass copy while a model is shown
    local function Cover(on)
      if K.covered == on then return end
      K.covered = on
      local n = math.max(0, (COVERS[cover_key] or 0) + (on and 1 or -1))
      COVERS[cover_key] = n
      -- only the first card to cover and the last to uncover change the screen
      if (on and n ~= 1) or (not on and n > 0) then return end
      for _, l in ipairs(spec.hide or {}) do VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, l, 0, not on) end
      if spec.backdrop then VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, spec.backdrop, 0, on) end
      if spec.on_cover then spec.on_cover(on) end
      Log("backdrop", tostring(on))
    end

    -- the place of the model for its box (the camera of options.toml [defaults.model_card])
    local function Place(H)
      local w, cam = H.want, H.camera or {}
      local b = w.box or {}
      H.placed_box, H.placed_turn = w.box, w.turn
      local eye_y, eye_z, look_y = cam.eye_y or 2.25, cam.eye_z or 12.5, cam.look_y or 1.6
      local ppm1, tall = cam.px_per_m_at_1m or 3060, cam.player_height or 1.7
      local d, sx, feet
      if w.fit then
        d, sx, feet = FitBox(b, H.fit or {}, ppm1, w.centre)
      else
        local h_px = math.max(40, (b.h or 742) * (w.height or 0.8))
        d = ppm1 * tall / h_px
        sx = (b.x or 0) + (b.w or 450) * (w.centre or 0.5)
        feet = (b.y or 0) + (b.h or 742) * (w.feet or 0.9)
      end
      local z = eye_z - d
      local ppm = ppm1 / d
      local look = look_y + (eye_y - look_y) * z / eye_z
      local x, y = (sx - 960) / ppm, look - (feet - 540) / ppm
      VRFW.host.menu_command(VRFW.commands.SET_CHARA_MODEL_POS, layer, 0, x, y, z, 0)
      VRFW.host.menu_command(CMD.TURN_CONTROL, layer, 0, false)
      VRFW.host.menu_command(CMD.ROT, layer, 0, 0, w.turn or cam.turn or -15, 0)
      Log("placed", w.card, string.format("%.2f %.2f %.2f", x, y, z), w.fit and string.format("fit box %.0f %.0f %.0f %.0f", b.x or 0, b.y or 0, b.w or 0, b.h or 0) or "")
    end

    local function Build(H)
      local w = H.want
      local uniform, flags = tonumber(w.uniform), tonumber(w.kit_flags) or 0
      if uniform == nil then
        local kit = VRFW.host.command(VRFW.commands.VRFW_CONTACT_KIT, w.card, w.team or 0)
        uniform = type(kit) == "table" and tonumber(kit.uniform) or 0
        flags = type(kit) == "table" and tonumber(kit.flags) or 0
      end
      -- a saved player (w.hdl) wears his worn outfit, else his switched-on card look
      if w.hdl ~= nil then uniform = VRFW.worn_look(w.hdl, uniform, flags) end
      local motion = 1
      local has, v = VRFW.host.command(VRFW.commands.GET_CHARA_INFO, w.card, 21)
      if has == true and type(v) == "number" and v ~= 0 then motion = v end
      VRFW.host.menu_command(CMD.SET_CHARA, layer, 0, H.chara, 0)
      VRFW.host.menu_command(VRFW.commands.SET_SCN_CHARA_REGIST_TYPE, layer, 0, 4, 0)
      VRFW.host.menu_command(CMD.KIT, layer, 0, uniform, motion, flags, 0)
      if ((w.team or 0) ~= 0 or w.uniform ~= nil) and uniform ~= 0 then VRFW.host.menu_command(CMD.BELONG_KIT, layer, 0, true) end
      VRFW.host.menu_command(CMD.MOTION, layer, 0, H.stand, 0, 0, 0, 0, 0)
      VRFW.host.menu_command(VRFW.commands.CHARA_MODEL_CHANGE, layer, 0, 0, 9, 0, KEY)
      Visible(false)
      Log("build", w.card, H.chara, string.format("uniform 0x%08X flags %d team %s clip %s", uniform % 4294967296,
        flags, tostring(w.team), tostring(H.clip and H.clip.name)))
    end

    -- a new card: the chara, the clip its motion set holds; built once nothing else loads
    local function Start(w)
      local chara = VRFW.host.command(CMD.TO_MODEL, w.card)
      if type(chara) ~= "number" or chara == 0 then
        Log("no chara", w.card)
        return nil
      end
      local base = VRFW.host.command(VRFW.commands.VRFW_CHARA_BASE, w.card)
      local set = type(base) == "number" and VRFW.host.command(VRFW.commands.VRFW_CHARA_MOTION_SET, base) or nil
      -- static: no clip list, the stand only (the clip answer still brings the camera and the fit envelope)
      local clips = w.static and "" or (w.clips or "")
      local clip = VRFW.host.command(VRFW.commands.VRFW_MODEL_CARD_CLIP, type(set) == "string" and set or "", clips)
      if type(clip) ~= "table" then clip = nil end
      return { want = w, chara = chara, set = set, clip = clip, camera = clip and clip.camera or nil,
        fit = clip and clip.fit or nil,
        stand = 2263925137 --[[立ち1L]], phase = "wait", n = 0, ok = 0 }
    end

    -- the character's scene object of model handle `h` (nil while it is not live)
    local function SceneObject(h)
      local ok, has, object = pcall(funcLuaCommand, CMD.OBJECT_OF, h)
      if ok and has == true and type(object) == "number" and object ~= 0 then return object end
      return nil
    end

    -- true when scene object `object` plays clip `clip`
    local function ClipPlaying(object, clip)
      local ok, playing = pcall(funcLuaCommand, CMD.IS_PLAYING, object, clip)
      return ok and playing == true
    end

    -- the built, placed and posed model goes up (stays hidden for a pool's hidden card)
    local function Show(H)
      Log("shown", H.want.card, H.clip and H.clip.name or "stand")
      if K.visible then
        Cover(true)
        Visible(true)
      else
        Visible(false)
      end
      H.phase = "up"
    end

    local function Free()
      Visible(false)
      VRFW.host.menu_command(CMD.SET_CHARA, layer, 0, 0, 0)
      VRFW.host.menu_command(VRFW.commands.CHARA_MODEL_CHANGE, layer, 0, 0, 9, 0, KEY)
      Log("released", K.held and K.held.want.card)
      K.held = nil
      K.free_frames = FREE_FRAMES
    end

    local function Busy(H)
      return H.phase == "load" or VRFW.host.command(CMD.LOADING, H.chara) == true
    end

    --- Sets the model the card wants (nil = none).
    function K.set_want(w)
      if w ~= nil and (w.card or 0) == 0 then w = nil end
      if same(w, K.want) then
        if w ~= nil and K.held ~= nil then K.held.want.box, K.held.want.turn = w.box, w.turn end
        return
      end
      if K.hold then w = nil end
      if same(w, K.want) then return end
      K.want = w
      if K.held ~= nil then K.held.leaving = true end
      if w == nil then Visible(false) Cover(false) end
    end

    --- Hides the model card.
    function K.hide() K.set_want(nil) end

    --- Shows (default) or hides the loaded model without freeing it: a hidden card still loads, so showing it later
    --- is only a visibility change (the swap of a pool, MC.pool).
    function K.show(on)
      on = on ~= false
      if K.visible == on then return end
      K.visible = on
      local H = K.held
      if H == nil or H.phase ~= "up" or H.leaving then return end
      if on then
        Cover(true)
        Visible(true)
      else
        Visible(false)
        Cover(false)
      end
    end

    --- True when the wanted model stands built and placed (shown, or hidden by K.show).
    function K.ready()
      return K.held ~= nil and K.held.phase == "up" and not K.held.leaving
    end

    --- Another screen with its own 3D model view opened over this one (on) / closed (off).
    function K.set_hold(on)
      on = on == true
      if K.hold == on then return end
      K.hold = on
      Log("hold", tostring(on))
      if on then
        K.set_want(nil)
      elseif K.closed then
        K.closed, K.opened = false, false
      end
    end

    --- True when nothing is held, wanted or being freed.
    function K.released()
      return K.held == nil and K.want == nil and K.free_frames <= 0
    end

    --- One frame of the model card.
    function K.step()
      if KEY == nil then KEY = VRFW.crc32("vrfw_model_card") end
      if not K.opened then
        K.opened = true
        if spec.backdrop and (COVERS[cover_key] or 0) == 0 then
          VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, spec.backdrop, 0, false)
        end
        VRFW.host.menu_command(VRFW.commands.OPEN_LAYER, layer, 0)
        -- the shop list base's scroll bar is not part of a card
        HideShopParts(layer, 0)
      end
      if K.free_frames > 0 then
        K.free_frames = K.free_frames - 1
        return
      end
      if K.hold then
        if K.held == nil and not K.closed then
          K.closed = true
          VRFW.host.menu_command(VRFW.commands.CLOSE_LAYER, layer)
          Log("layer closed while another screen's model view is up")
        end
        if K.held == nil then return end
      end
      local H = K.held
      if H ~= nil and H.leaving then
        Visible(false)
        if H.phase == "load" and H.n < MAX_FRAMES then
          H.n = H.n + 1
          if VRFW.host.menu_command(CMD.COMPLETE, layer, 0, 0) ~= true then return end
        end
        Free()
        return
      end
      if H == nil then
        if K.want == nil then return end
        H = Start(K.want)
        if H == nil then
          K.want = nil
          Cover(false)
          return
        end
        K.held = H
      end
      H.n = H.n + 1
      if H.phase == "wait" then
        if VRFW.host.command(CMD.LOADING, H.chara) == true and H.n < MAX_FRAMES then return end
        Build(H)
        H.phase, H.n, H.ok = "load", 0, 0
      elseif H.phase == "load" then
        -- the engine draws a new model as soon as it exists (Build's Visible(false) comes before it has a handle):
        -- it stays hidden until it is placed and its clip plays, or stays hidden for a pool's hidden card
        Visible(false)
        if VRFW.host.menu_command(CMD.COMPLETE, layer, 0, 0) == true then H.ok = H.ok + 1 else H.ok = 0 end
        if H.ok < SETTLE and H.n < MAX_FRAMES then return end
        -- every model view shares one menu camera and the end of any of them deletes it (the team dock's, say): the
        -- card names its framing again, or its model stands far off and small
        VRFW.host.command(VRFW.commands.MENU_CAMERA_SET, FRAMING)
        Place(H)
        local c, h = H.clip, Handle()
        if c ~= nil and c.attach then
          local done, why = false, "no model handle"
          if h then done, why = VRFW.host.command(VRFW.commands.VRFW_MODEL_CARD_PACK, h, c.pack) end
          Log("pack", c.pack, tostring(done), tostring(why))
          if done ~= true then
            -- the pack did not load: the stand stays (never a clip the model cannot play)
            H.clip = nil
          end
        end
        H.phase, H.n = "live", 0
      elseif H.phase == "live" then
        -- the clip goes to the model only once its scene object is live: MODEL_COMPLETE turns true a step or more
        -- before, and a clip sent then may be lost (the model drew its bind pose; model-card.md section 4)
        Visible(false)
        local h = Handle()
        local object = h and SceneObject(h) or nil
        if object == nil and H.n < MAX_FRAMES then return end
        Log("live", H.n, tostring(object ~= nil))
        -- the clip plays on the built model itself, as retail ChangeCharaModel does (CMD.MOTION would only hand it to
        -- the next build); a clip of a pack just attached plays once the pack is on the model
        local played = false
        if H.clip ~= nil and H.clip.clip ~= H.stand and h then
          played = pcall(funcLuaCommand, CMD.PLAY, h, H.clip.clip)
          Log("play", H.clip.name, tostring(played))
        end
        if not played then
          -- the build's own stand has played since the build
          Show(H)
          return
        end
        H.object, H.phase, H.n = object, "pose", 0
      elseif H.phase == "pose" then
        -- hidden until the clip is confirmed playing alone, then one step more: shown in the step of the play, the
        -- first frame drew the bind pose (T-pose) before the animation update of the clip; shown while the stand it
        -- replaced still faded out, the first frames drew a mix of both (arms on the way to their pose)
        Visible(false)
        if H.confirmed then
          Show(H)
          return
        end
        local h = Handle()
        local playing = H.object ~= nil and ClipPlaying(H.object, H.clip.clip)
          and (h == nil or (VRFW.host.command(VRFW.commands.VRFW_MODEL_CARD_SETTLE, h, H.clip.clip) or 0) == 0)
        if not playing and H.n < MAX_FRAMES then return end
        Log("posing", H.clip.name, H.n, tostring(playing))
        if playing then
          H.confirmed = true
        else
          Show(H)
        end
      elseif H.phase == "up" then
        if not same_box(H.placed_box, H.want.box) or H.placed_turn ~= H.want.turn then Place(H) end
      end
    end

    return K
  end

  --- Advanced: A pool of model cards on `spec.layers` (one layer each, same box): it keeps the wanted models loaded
  --- and hidden and shows the current one by a visibility change, so switching between them is instant. `spec` is a
  --- card's spec (backdrop, hide, log, ...) with `layers` (the layers' hashes) instead of `layer`.
  function MC.pool(spec)
    local P = {}
    local slots = {}
    local list = {}
    COVERS[spec.backdrop or 0] = 0
    for i, layer in ipairs(spec.layers) do
      local own = {}
      for key, value in pairs(spec) do own[key] = value end
      own.layer, own.layers, own.cover_shared = layer, nil, true
      slots[i] = MC.new(own)
      slots[i].show(false)
    end

    -- the pool's slots for `list` (the current card first, then the ones worth keeping loaded): cards a slot already
    -- holds stay, new ones take free slots (the others only once the current one stands, so it loads first), then the
    -- current card is shown and every other one hidden
    local function Apply()
      if #slots == 0 or list[1] == nil then return end
      local at, owner = {}, {}
      for n, w in ipairs(list) do
        for i, K in ipairs(slots) do
          if not owner[i] and K.want ~= nil and same(K.want, w) then
            owner[i], at[n] = true, i
            break
          end
        end
      end
      local current_ready = at[1] ~= nil and slots[at[1]].ready()
      local free = {}
      for i, K in ipairs(slots) do
        if not owner[i] and K.want == nil then free[#free + 1] = i end
      end
      for i, K in ipairs(slots) do
        if not owner[i] and K.want ~= nil then free[#free + 1] = i end
      end
      local taken = 0
      for n, w in ipairs(list) do
        if at[n] == nil and (n == 1 or current_ready) and free[taken + 1] ~= nil then
          taken = taken + 1
          local i = free[taken]
          slots[i].show(false)
          slots[i].set_want(w)
          owner[i], at[n] = true, i
        end
      end
      -- the card to show goes up before the old one goes down, so the backdrop never drops between them
      if at[1] ~= nil then slots[at[1]].show(true) end
      for i, K in ipairs(slots) do
        if i ~= at[1] then K.show(false) end
      end
    end

    --- Sets the card to show (nil = none: every model is freed) and the others worth keeping loaded, in order of
    --- worth (each a card want as K.set_want takes).
    function P.set(current, preload)
      if current == nil or (current.card or 0) == 0 then
        list = {}
        for _, K in ipairs(slots) do K.set_want(nil) end
        return
      end
      list = { current }
      for _, w in ipairs(preload or {}) do
        local known = false
        for _, have in ipairs(list) do
          if same(have, w) then known = true break end
        end
        if not known and (w.card or 0) ~= 0 and #list < #slots then list[#list + 1] = w end
      end
      -- the box of a held card follows the current one (K.set_want of an unchanged card only updates it)
      for _, w in ipairs(list) do w.box = current.box end
      Apply()
    end

    --- Frees every model.
    function P.hide() P.set(nil) end

    --- Another screen with its own 3D model view opened over this one (on) / closed (off).
    function P.set_hold(on)
      for _, K in ipairs(slots) do K.set_hold(on) end
    end

    --- True when no slot holds, wants or frees a model.
    function P.released()
      for _, K in ipairs(slots) do
        if not K.released() then return false end
      end
      return true
    end

    --- One frame: every slot steps, then the pool places what is ready.
    function P.step()
      for _, K in ipairs(slots) do K.step() end
      Apply()
    end

    return P
  end
end
