-- lua_patch.scope: every (wraps the plate include's status base colour write at load, in the VMs that define it)

-- The player plate include (personal_plate_inc) writes the same colour to the 5 meshes of its status base every frame:
-- the plate's PostStep calls UpdateFormationStatusBaseMatColor, which asks IS_OPEN_LAYER (0x9D688EB3) and then sets
-- the mesh colour (0x25E47B45) five times, a constant (0.388, 0.490, 0.616) on a layer and instance fixed in the
-- include. No mod and no other retail line writes those meshes' colour, so the write is needed only when a layer may
-- have come up again: once, then after each layer callback of this script (set-up, open, open end, layer group change).
-- The callbacks are wrapped straight (VRFW.host.wrap), so the gate holds in every VM: until 2026-11-30 it was a
-- VRFW.host.on handler on the script's stem, which never runs in a VM without a framework host or a script name
-- (unnamed VMs wrote the colour every frame: ~670 writes a second in the story team dock, loader10.log 19:21:52).
if type(rawget(_ENV, "UpdateFormationStatusBaseMatColor")) == "function" and type(VRFW) == "table"
    and type(VRFW.host) == "table" and type(VRFW.host.wrap) == "function" then
  local due = true                   -- a layer callback ran since the colour was last written
  for _, point in ipairs({ "OnSetupLayer", "OnOpenLayer", "OnOpenEndLayer", "OnChangeLayerGroup" }) do
    if type(rawget(_ENV, point)) == "function" then
      VRFW.host.wrap(point, function(game_callback)
        return function(...)
          due = true
          return game_callback(...)
        end
      end, { id = "VRFW.status_base_color." .. point })
    end
  end
  VRFW.host.wrap("UpdateFormationStatusBaseMatColor", function(game_color)
    return function(...)
      if not due then
        return
      end
      due = false
      return game_color(...)
    end
  end, { id = "VRFW.status_base_color" })
end
