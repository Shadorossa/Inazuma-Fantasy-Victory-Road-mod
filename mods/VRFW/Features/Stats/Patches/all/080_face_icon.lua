-- lua_patch.scope: used
if VRFW.face_icon == nil then
  local F = {
    FACE = VRFW.commands.FACE_ICON,
    RESET = VRFW.commands.MODEL_SLOT_RESET,
    SWAP = VRFW.commands.FACE_ICON_ART,   -- (layer, idx, mesh, slot, chara, 0, art type, true, true, true, 5)
    COMPANION = VRFW.commands.VRFW_PICTURE_COMPANION,   -- (layer, idx, picture mesh, companion mesh) -> held
    MESH_VISIBLE = VRFW.commands.SET_MESH_VISIBLE,   -- (layer, mesh, on, idx)
    NODE_VISIBLE = 2158717427,   -- (layer, node, on, idx)
    TEXT_VISIBLE = VRFW.commands.TEXT_VISIBLE,   -- (layer, text node, on, idx)
    SCALE = VRFW.commands.SET_LAYER_LOCAL_SCALE,          -- (layer, sx, sy, sz, idx)
    POS = VRFW.commands.SET_LAYER_LOCAL_POS,            -- (layer, x, y, z, idx)
    CHARA_OF_CARD = VRFW.commands.PARAM_TO_CHARA,   -- (chara_param id) -> chara id
    -- the art type of an aura's portrait by aura type (keshin, armour, Mix-Max, totem, bond, awakening, mode change), as
    -- the retail aura windows draw it: opts.art of request / face / card
    AURA_ART = {[0] = 8, [1] = 8, [2] = 12, [3] = 14, [4] = 8, [5] = 8, [6] = 12},
    CARD = {
      MESH = VRFW.name_ids._icon_chr_dmy_l01 --[[_icon_chr_dmy_l01]], SLOT = 21929195 --[[icon_chr_dmy_l01]], NAME = 170976702 --[[_text_chr01]],
      RH = 156, OX = 59, OY = 11,
      -- the portrait's background and gradient: hidden unless opts.portrait
      FRAME = {2907077971 --[[_icon_chr_base_l01]], 2211886546 --[[_icon_chr_gradation_l01]]},
      HIDE = {
        960763094 --[[_seasonal_frame_l01]], 2508362790 --[[_avatar_frame_l01]], 3345942320 --[[_icon_chr_focus_l01]],
        1721769611 --[[_icon_chr_position_dmy_l01]], 3895971012 --[[_icon_base_l01]],
        32585899 --[[_icon_chr_type_dmy_l01]], 814224422 --[[_icon_lock01]], 2815608092 --[[_icon_captain01]],
        3203992661 --[[_icon_ai_role_dmy01]], 1343488901 --[[_gtxt_lv_l01]], 2635558741 --[[_icon_card01]],
        1458727926 --[[_icon_chr_def01_l]], 2942116298 --[[_icon_chr_grayout01]], 338392935 --[[_basara_avatar_l01]],
        1451641049 --[[_num_chr_dmy_l01]], 3482261859 --[[_num_chr_dmy_l02]], 4280102433 --[[_gauge_exp_base_l01]],
        3724093868 --[[_gauge_exp_l01]], 897168128 --[[_icon_synergy_l01]], 2893079226 --[[_icon_synergy_l02]],
        3098974311 --[[_leader_base01]], 3330617040 --[[_gtxt_leader01]],
      },
      HIDE_NODES = {
        3279539624 --[[_pos_base02]], 1387831794 --[[_pos_leader01]], 3524586656 --[[_pos_ai_role01]],
        2265056496 --[[_num_chr_l01]], 504059210 --[[_num_chr_l02]], 3442901805 --[[_pos_gauge_exp_l01]],
      },
    },
    shown = {},                  -- "layer:idx:mesh" -> { layer, idx, key, mesh, look, state = waiting / drawn / failed }
    watchers = {},               -- "layer:idx" -> { layer, idx }: the instances whose loading a when_ready call waits out.
    card_key = {},
    card_at = {},                -- "layer:idx" -> the scale and place last sent by F.card (sent again only when moved)
  }
  --- Character face icons on menu layers: request, face, card. Call only from OnInit, Step or another callback.
  VRFW.face_icon = F

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW.FaceIcon")
    logger(...)
  end

  -- the chara key of `who` (nil, reason when there is none); a player handle form answers key, nil, handle, kind
  local function key_of(who)
    if type(who) == "number" then
      return who ~= 0 and who or nil, "no character"
    end
    if type(who) ~= "table" then
      return nil, "no character"
    end
    if type(who.handle) == "number" and who.handle ~= 0 then
      return type(who.chara) == "number" and who.chara or 0, nil, who.handle,
        type(who.kind) == "number" and who.kind or 0
    end
    if type(who.chara) == "number" and who.chara ~= 0 then
      return who.chara
    end
    if type(who.card) == "number" and who.card ~= 0 then
      local ok, id = pcall(funcLuaCommand, F.CHARA_OF_CARD, who.card)
      if ok and type(id) == "number" and id ~= 0 then
        return id
      end
      return nil, string.format("card %d has no character", who.card)
    end
    return nil, "no character"
  end

  -- The fixed role of `who` drawn outside a live team (no handle): its card's ({ card = id }, or a number that is a
  -- card id), else its character's main card's (the first of its cards) - "coach", "manager" or false (a player).
  -- The scripts VM answers it (CMND_VRFW_CARD_STAFF_ROLE): a menu VM has no VRFW.character. Static data: kept per
  -- card / character for the session.
  local roles = {}
  local function fixed_role(who)
    if type(who) == "table" and type(who.handle) == "number" and who.handle ~= 0 then
      return false
    end
    local card, chara
    if type(who) == "number" then
      card, chara = who, who
    elseif type(who) == "table" then
      card, chara = who.card, who.chara
    end
    local k = tostring(card) .. ":" .. tostring(chara)
    if roles[k] == nil then
      roles[k] = VRFW.host.command(VRFW.commands.VRFW_CARD_STAFF_ROLE, card or 0, chara or 0) or false
    end
    return roles[k]
  end

  -- `opts` with the fixed role of `who` (docs/framework/card-look.md «Fixed roles»): a coach or manager card drawn outside a
  -- live team shows its role's outfit, not a team's kit. A caller's own role (opts.coach / opts.manager set, even
  -- false) or an art face is kept as given.
  local function with_role(who, opts)
    if opts ~= nil and (opts.art ~= nil or opts.coach ~= nil or opts.manager ~= nil) then
      return opts
    end
    local role = fixed_role(who)
    if not role then
      return opts
    end
    local o = {}
    for k, v in pairs(opts or {}) do
      o[k] = v
    end
    o.kit, o.keeper, o.use_args = nil, nil, nil
    o.coach, o.manager = role == "coach", role == "manager"
    return o
  end

  local function fail(k, layer, idx, mesh, key, why, look)
    VRFW.host.menu_command(F.MESH_VISIBLE, layer, mesh, false, idx)
    local s = F.shown[k]
    if s ~= nil and s.state == "failed" and s.key == key and s.look == look then
      return false
    end
    F.shown[k] = { layer = layer, idx = idx, key = key, mesh = mesh, look = look, state = "failed" }
    log("face not drawn", layer, idx, tostring(key), why)
    return false
  end

  local function request(layer, idx, key, mesh, slot, opts, handle, kind)
    opts = opts or {}
    handle, kind = handle or 0, kind or 0
    VRFW.host.menu_command(F.RESET, layer, idx, slot)
    if type(SetDisableForceCharaInvalidUseTarget) == "function" then
      pcall(SetDisableForceCharaInvalidUseTarget)
    end
    local ok, r
    if opts.art ~= nil then
      -- An aura or Mix-Max art face (retail SwapLayerFaceIconTex) uses the same slot cache and loading flag as a face.
      ok, r = pcall(funcLuaMenuCommand, F.SWAP, layer, idx, mesh, slot, key, 0, opts.art, true, true, true, 5)
    elseif opts.coach or opts.manager then
      ok, r = pcall(funcLuaMenuCommand, F.FACE, layer, idx, opts.face_only == true, mesh, slot, handle, kind, key,
        opts.kit or 0, false, opts.use_args == true, 0, opts.coach == true, false, -1, 0, opts.manager == true)
    elseif opts.use_args or opts.kit ~= nil or opts.keeper ~= nil then
      ok, r = pcall(funcLuaMenuCommand, F.FACE, layer, idx, opts.face_only == true, mesh, slot, handle, kind, key,
        opts.kit or 0, opts.keeper == true, opts.use_args == true)
    else
      ok, r = pcall(funcLuaMenuCommand, F.FACE, layer, idx, opts.face_only == true, mesh, slot, handle, kind, key)
    end
    if type(SetEnableForceCharaInvalidUseTarget) == "function" then
      pcall(SetEnableForceCharaInvalidUseTarget)
    end
    if not ok or r == false then
      return false, ok and "refused" or tostring(r)
    end
    return true
  end

  --- VRFW.face_icon.request(layer, idx, who, mesh, slot[, opts]): starts loading the face of `who` (a card or character drawn without a handle shows its fixed role, unless opts.coach / opts.manager say otherwise). Returns false when there is no face. Call only from OnInit, Step or another callback.
  function F.request(layer, idx, who, mesh, slot, opts)
    opts = with_role(who, opts)
    local key, _, handle, kind = key_of(who)
    if key == nil then
      VRFW.host.menu_command(F.RESET, layer, idx, slot)
      return false
    end
    return (request(layer, idx, key, mesh, slot, opts, handle, kind))
  end

  local function paint_id(mesh)
    return "VRFW.face_icon " .. tostring(mesh)
  end

  -- The face paint of one mesh: the face asked for once on the set-up instance and its mesh shown. The framework keeps
  -- the mesh hidden until the face's texture is in, and the engine shows it then (docs/framework/paint.md §4).
  local function face_paint(k, want)
    return function(layer, idx)
      local asked, why = request(layer, idx, want.key, want.mesh, want.slot, want.opts, want.handle, want.kind)
      if not asked then
        fail(k, layer, idx, want.mesh, want.key, why, want.look)
        want.state = "failed"
        F.shown[k] = want
        return
      end
      want.state = "drawn"
      VRFW.host.menu_command(F.MESH_VISIBLE, layer, want.mesh, true, idx)
    end
  end

  local function answer(state)
    if state == "failed" then
      return false
    end
    return state == "drawn" and "drawn" or "loading"
  end

  --- VRFW.face_icon.face(layer, idx, who, mesh, slot[, opts]): paints the face of `who` (opts.art: an aura art type; without a handle and without opts.coach / opts.manager, its fixed role) on its instance: now when it is set up, else at its setup, and again at every later setup. Returns "drawn", "loading" (the instance is not set up yet) or the failure. Call only from OnInit, Step or another callback.
  function F.face(layer, idx, who, mesh, slot, opts)
    opts = with_role(who, opts)
    local k = layer .. ":" .. idx .. ":" .. mesh
    local key, why, handle, kind = key_of(who)
    if key == nil then
      VRFW.paint.off(layer, idx, paint_id(mesh))
      VRFW.host.menu_command(F.MESH_VISIBLE, layer, mesh, false, idx)
      if why ~= "no character" then
        return fail(k, layer, idx, mesh, 0, why)
      end
      F.shown[k] = nil
      return false
    end
    -- a player's look names his kit too: the same character in another kit is another face
    local look = (opts and opts.art) and ("art" .. opts.art) or (opts and opts.coach) and "coach"
      or (opts and opts.manager) and "manager"
      or ("player:" .. tostring(opts and opts.kit or 0) .. ":" .. tostring(opts ~= nil and opts.keeper == true))
    if handle ~= nil then
      look = look .. ":" .. handle
    end
    local s = F.shown[k]
    if s ~= nil and s.key == key and s.mesh == mesh and s.look == look then
      return answer(s.state)
    end
    local want = { layer = layer, idx = idx, key = key, mesh = mesh, look = look, slot = slot, opts = opts,
      handle = handle, kind = kind, state = "waiting" }
    F.shown[k] = want
    VRFW.paint.on(layer, idx, paint_id(mesh), face_paint(k, want))
    return answer(want.state)
  end

  --- VRFW.face_icon.place(layer, idx, x, y, size): moves the card face of instance idx to (x, y) at `size` px tall, keeping its face. Move an instance drawn by F.card only through it: F.card skips a move to the place it last sent, so a position sent straight to the layer is never undone. Call only from OnInit, Step or another callback.
  function F.place(layer, idx, x, y, size)
    local C = F.CARD
    local s = size / C.RH
    local k = layer .. ":" .. idx
    -- a menu that draws its page again every frame sends nothing for a face that did not move
    local at = s .. "," .. x .. "," .. y
    if F.card_at[k] ~= at then
      F.card_at[k] = at
      VRFW.host.menu_command(F.SCALE, layer, s, s, 1, idx)
      VRFW.host.menu_command(F.POS, layer, x - C.OX * s, -y - C.OY * s, 0, idx)
    end
  end

  --- VRFW.face_icon.card(layer, idx, who, x, y, size[, opts]): draws a card face at (x, y). Returns as face. Call only from OnInit, Step or another callback.
  function F.card(layer, idx, who, x, y, size, opts)
    local C = F.CARD
    local k = layer .. ":" .. idx
    F.place(layer, idx, x, y, size)
    local mode = (opts and opts.portrait) and "portrait" or "face"
    if F.card_key[k] == nil then
      for _, m in ipairs(C.HIDE) do
        VRFW.host.menu_command(F.MESH_VISIBLE, layer, m, false, idx)
      end
      for _, n in ipairs(C.HIDE_NODES) do
        VRFW.host.menu_command(F.NODE_VISIBLE, layer, n, false, idx)
      end
      VRFW.host.menu_command(F.TEXT_VISIBLE, layer, C.NAME, false, idx)
    end
    if F.card_key[k] ~= mode then
      for _, m in ipairs(C.FRAME) do
        VRFW.host.menu_command(F.MESH_VISIBLE, layer, m, mode == "portrait", idx)
      end
      if F.card_key[k] ~= nil or mode == "portrait" then
        log("card", k, "now", mode)
      end
      F.card_key[k] = mode
    end
    return F.face(layer, idx, who, C.MESH, C.SLOT, opts)
  end

  --- VRFW.face_icon.companion(layer, idx, mesh, companion): the part drawn round a face just asked on `mesh` (its frame,
  --- mesh `companion`) waits hidden with it and shows with it once its texture is in (docs/framework/paint.md §4). Call
  --- right after request / face; returns true when held (false: no face of that mesh is pending, the part follows the
  --- script). Call only from OnInit, Step or another callback.
  function F.companion(layer, idx, mesh, companion)
    return VRFW.host.command(F.COMPANION, layer, idx, mesh, companion) == true
  end

  --- VRFW.face_icon.pending(): whether a face waits for its instance's setup. Safe at load.
  function F.pending()
    for _, s in pairs(F.shown) do
      if s.state == "waiting" then
        return true
      end
    end
    return false
  end

  local WHEN_READY = "VRFW.face_icon.when_ready"

  --- VRFW.face_icon.when_ready(layer, idx, fn): fn() runs once instance idx of layer is set up: now when it is, else at its setup (the engine applies a face or an icon asked for on it when its texture is in); a newer call for the same instance replaces it. Call only from OnInit, Step or another callback.
  function F.when_ready(layer, idx, fn)
    local k = layer .. ":" .. idx
    F.watchers[k] = { layer = layer, idx = idx }
    VRFW.paint.on(layer, idx, WHEN_READY, function(l, i)
      VRFW.paint.off(l, i, WHEN_READY)
      F.watchers[k] = nil
      fn()
    end)
  end

  --- VRFW.face_icon.loading(layer, idx, mesh): whether the face of that mesh waits for its instance's setup. Safe at load.
  function F.loading(layer, idx, mesh)
    local s = F.shown[layer .. ":" .. idx .. ":" .. mesh]
    return s ~= nil and s.state == "waiting"
  end

  --- VRFW.face_icon.forget(layer[, idx[, mesh]]): forgets the face state and paints of one mesh, of one instance, or of every instance of the layer. Safe at load.
  function F.forget(layer, idx, mesh)
    for k, s in pairs(F.shown) do
      if s.layer == layer and (idx == nil or s.idx == idx) and (mesh == nil or s.mesh == mesh) then
        VRFW.paint.off(s.layer, s.idx, paint_id(s.mesh))
        F.shown[k] = nil
      end
    end
    if mesh ~= nil then
      return
    end
    for k, w in pairs(F.watchers) do
      if w.layer == layer and (idx == nil or w.idx == idx) then
        VRFW.paint.off(w.layer, w.idx, WHEN_READY)
        F.watchers[k] = nil
      end
    end
    if idx ~= nil then
      F.card_key[layer .. ":" .. idx], F.card_at[layer .. ":" .. idx] = nil, nil
      return
    end
    local pre = layer .. ":"
    for k in pairs(F.card_key) do
      if k:sub(1, #pre) == pre then
        F.card_key[k] = nil
      end
    end
    for k in pairs(F.card_at) do
      if k:sub(1, #pre) == pre then
        F.card_at[k] = nil
      end
    end
  end
end
