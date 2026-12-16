-- Helpers shared by graft patch files; parts taken with --@lib.
--@section Wrap --- Advanced: 
--- Wraps global `name` once for `owner` with `parts`: `before` and `after` run in a pcall with the same arguments, `around(previous, ...)` makes the call; answers true, or false, why.
local function Wrap(owner, name, parts)
  local function failed(phase, err)
    if parts.on_error ~= nil then
      parts.on_error(err, phase)
    else
      VRFW.host.note(owner, name .. " " .. phase .. " error: " .. tostring(err))
    end
  end
  return VRFW.host.wrap_once(name, owner, function(previous, ...)
    if parts.before ~= nil then
      local ok, err = pcall(parts.before, ...)
      if not ok then
        failed("before", err)
      end
    end
    local results
    if parts.around ~= nil then
      results = table.pack(parts.around(previous, ...))
    else
      results = table.pack(previous(...))
    end
    if parts.after ~= nil then
      local ok, err = pcall(parts.after, ...)
      if not ok then
        failed("after", err)
      end
    end
    return table.unpack(results, 1, results.n)
  end)
end
--@section WrapAfter --- Advanced: 
--- Wraps global `name` once for `owner`: runs `after` with the same arguments after the previous function (needs the Wrap section).
local function WrapAfter(owner, name, after, on_error)
  return Wrap(owner, name, { after = after, on_error = on_error })
end
--@section DropAuraArt --- Advanced: 
--- The character an aura item's art shows: its own (info 17), or the one of its partner card (info 19).
local function DropAuraChara(item)
  local has_chara, chara = VRFW.host.command(@crc:CMND_GET_SOCCER_SKILL_INFO@, item, 17)
  if has_chara and type(chara) == "number" and chara ~= 0 then
    return chara
  end
  local has_card, card = VRFW.host.command(@crc:CMND_GET_SOCCER_SKILL_INFO@, item, 19)
  if has_card and type(card) == "number" and card ~= 0 then
    local partner = VRFW.host.command(VRFW.commands.PARAM_TO_CHARA, card)
    if type(partner) == "number" then
      return partner
    end
  end
  return 0
end

--- Draws the aura's portrait on (mesh, slot) as the game's aura windows do (VRFW.face_icon.AURA_ART); `screen` holds FACE.
local function DropAuraPortrait(screen, layer, instance, mesh, slot, chara, kind)
  local art = VRFW.face_icon.AURA_ART[kind] or VRFW.face_icon.AURA_ART[0]
  if art == 12 and VRFW.host.menu_command(VRFW.commands.HAS_MIX_ART, chara) ~= true then
    art = nil
  end
  if art ~= nil then
    local ok, drawn = pcall(funcLuaMenuCommand, screen.FACE, layer, instance, mesh, slot, chara, 0, art, true, true, true, 5)
    if ok and drawn ~= false then
      return true
    end
    VRFW.host.menu_command(VRFW.commands.MODEL_SLOT_RESET, layer, instance, slot)
  end
  return VRFW.face_icon.request(layer, instance, chara, mesh, slot)
end
--@section HiddenLayer --- Advanced: 
--- Keeps instances of a menu layer hidden for `owner`: `opts.instances` (default {0}) while `opts.when()` answers true (no `when` = always; an error = shown). Every request to show them becomes a hide, and an opening, set-up or open callback of the layer is followed by a hide; answers `apply()`, which hides them again when the layer is open (for the frames the engine re-shows the layer natively).
local function KeepLayerHidden(owner, layer, opts)
  opts = opts or {}
  local set_visible = @crc:CMND_SET_LAYER_VISIBLE@
  local instances = opts.instances or {0}
  local listed = {}
  for _, index in ipairs(instances) do
    listed[index] = true
  end
  local function hidden(index)
    if listed[index or 0] ~= true then
      return false
    end
    if opts.when == nil then
      return true
    end
    local ok, answer = pcall(opts.when)
    return ok and answer == true
  end
  local function hide_all()
    for _, index in ipairs(instances) do
      if hidden(index) then
        VRFW.host.menu_command(set_visible, layer, index, false)
      end
    end
  end
  VRFW.host.hook_command({set_visible, @crc:CMND_OPEN_LAYER@, @crc:CMND_OPEN_LAYER_ARRAY@}, function(nxt, id, target, index, visible, ...)
    if target ~= layer then
      return nxt(id, target, index, visible, ...)
    end
    if id == set_visible then
      if visible == true and hidden(index) then
        return nxt(id, target, index, false, ...)
      end
      return nxt(id, target, index, visible, ...)
    end
    local results = table.pack(nxt(id, target, index, visible, ...))
    hide_all()
    return table.unpack(results, 1, results.n)
  end, owner, {menu = true, priority = VRFW.host.INNERMOST})
  for _, point in ipairs({"OnSetupLayer", "OnOpenLayer"}) do
    VRFW.host.wrap_once(point, owner, function(previous, target, index, ...)
      local results = table.pack(previous(target, index, ...))
      if target == layer then
        pcall(hide_all)
      end
      return table.unpack(results, 1, results.n)
    end, {create = true})
  end
  return function()
    if VRFW.host.menu_command(@crc:CMND_IS_OPEN_LAYER@, layer) == true then
      hide_all()
    end
  end
end
--@section FollowCarrier --- Advanced:
--- Follows the game's open and close of retail layer `carrier` (the layer a graft's own parts hang on or stand by) for `owner`, from the engine's callbacks only (OnOpenLayer, OnCloseLayer; nothing is asked, nothing runs per frame). The game hides its match HUD for a cut-in, a scene or a keshin by closing every open layer of its HUD menus and shows it by opening its own layers again (Menu.HudLayerGroupsHide / Show -> 0x4FA320 / 0x4FA1D0 -> menu vt+0xC0 / +0xB8 -> each layer 0x5371A0 / 0x5370F0), so parts that follow their carrier hide and come back with it. Answers `up(instance)`: false from the game's close of that carrier instance (a close without an instance: every instance) until the game opens it again; true before any callback. `opts.on_down(instance)` runs in the close callback, `opts.on_up(instance)` in the open one.
local function FollowCarrier(owner, carrier, opts)
  opts = opts or {}
  local function unsigned(id)
    if type(id) == "string" then id = VRFW.crc32(id) end
    if type(id) ~= "number" then return nil end
    return id < 0 and id + 4294967296 or id
  end
  carrier = unsigned(carrier)
  -- `all` = every instance down (a close without an instance); `instances[i]` = true down / false up, over `all`
  local state = { all = false, instances = {} }
  local function up(instance)
    local down = state.instances[instance or 0]
    if down == nil then
      return not state.all
    end
    return not down
  end
  local function mark(layer, instance, down, callback)
    if unsigned(layer) ~= carrier then
      return
    end
    if type(instance) == "number" then
      state.instances[instance] = down
    else
      state.all, state.instances = down, {}
    end
    if callback ~= nil then
      local ok, err = pcall(callback, instance)
      if not ok then
        VRFW.host.note(owner, "carrier callback error: " .. tostring(err))
      end
    end
  end
  for point, down in pairs({ OnCloseLayer = true, OnOpenLayer = false }) do
    local ok, why = VRFW.host.wrap_once(point, owner .. ".carrier", function(previous, layer, instance, ...)
      local results = table.pack(previous(layer, instance, ...))
      mark(layer, instance, down, down and opts.on_down or opts.on_up)
      return table.unpack(results, 1, results.n)
    end, { create = true })
    if not ok then
      VRFW.host.note(owner, "no " .. point .. " wrap (" .. tostring(why) .. "): the parts do not follow their carrier")
    end
  end
  return { up = up }
end
