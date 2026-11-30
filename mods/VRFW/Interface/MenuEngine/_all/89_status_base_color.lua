-- lua_patch.scope: every (wraps the plate include's status base colour write at load, in the VMs that define it)

-- The player plate include (personal_plate_inc) writes the same colour to the 5 meshes of its status base every frame:
-- the plate's PostStep calls UpdateFormationStatusBaseMatColor, which asks IS_OPEN_LAYER (0x9D688EB3) and then sets
-- the mesh colour (0x25E47B45) five times, a constant (0.388, 0.490, 0.616) on a layer and instance fixed in the
-- include. The 2026-11-29 17:45 census counted ~8-28 k of those writes a second (`?:0 < victoryroaddeluxe_header_hooks
-- :45`, the retail PostStep under the header's wrapper). No mod and no other retail line writes those meshes' colour,
-- so the write is needed only when a layer may have come up again: once, then after each layer callback of this script
-- (set-up, open, open end, layer group change). Until 2026-11-29 18:41 the gate was the kept layer answers'
-- version, which is nil in a VM that keeps none (a post-slot layer command every frame, no frame entry): those VMs
-- still wrote ~400 a second (loader_fps.log 18:54 census).
if type(rawget(_ENV, "UpdateFormationStatusBaseMatColor")) == "function" and type(VRFW) == "table"
    and type(VRFW.host) == "table" and type(VRFW.host.wrap) == "function" and type(VRFW.host.on) == "function" then
  local due = true                   -- a layer callback ran since the colour was last written
  local script = VRFW.host.script()
  if script ~= nil then
    for _, point in ipairs({ "OnSetupLayer", "OnOpenLayer", "OnOpenEndLayer", "OnChangeLayerGroup" }) do
      pcall(VRFW.host.on, script, point, { id = "VRFW.status_base_color." .. point, phase = "before", create = true,
        fn = function() due = true end })
    end
  end
  VRFW.host.wrap("UpdateFormationStatusBaseMatColor", function(game_color)
    return function(...)
      if not due then
        return
      end
      due = script == nil            -- with no script name no callback tells: the retail write every call
      return game_color(...)
    end
  end, { id = "VRFW.status_base_color" })
end
