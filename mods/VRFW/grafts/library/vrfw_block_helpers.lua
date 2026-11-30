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
    local partner = VRFW.host.command(347353059, card)
    if type(partner) == "number" then
      return partner
    end
  end
  return 0
end

--- Draws the aura's portrait on (mesh, slot) as the game's aura windows do (VRFW.face_icon.AURA_ART); `screen` holds FACE.
local function DropAuraPortrait(screen, layer, instance, mesh, slot, chara, kind)
  local art = VRFW.face_icon.AURA_ART[kind] or VRFW.face_icon.AURA_ART[0]
  if art == 12 and VRFW.host.menu_command(2208175668 --[[has Mix-Max face art]], chara) ~= true then
    art = nil
  end
  if art ~= nil then
    local ok, drawn = pcall(funcLuaMenuCommand, screen.FACE, layer, instance, mesh, slot, chara, 0, art, true, true, true, 5)
    if ok and drawn ~= false then
      return true
    end
    VRFW.host.menu_command(4176779611 --[[ResetFaceIcon]], layer, instance, slot)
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
