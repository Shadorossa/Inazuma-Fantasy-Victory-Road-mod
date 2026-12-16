-- The doors and exits of the map a walker is on (VRFW.Map.Walk, docs/framework/map-walk.md), on the field HUD's frames
-- while a field mode is on: a door is a map jump, an exit does what the mode's `exit` says.
do
  local EVERY = 6   -- frames between two looks at the walker's place
  local log = VRFW.logger.new("map_walk")
  local frame = 0

  local function step()
    frame = (frame + 1) % EVERY
    if frame ~= 0 then return end
    local mode, walk = VRFW.field_walk.mode()
    if mode == nil then return end
    if (tonumber(VRFW.host.command(VRFW.commands.VRFW_MAP_WALK_GATES)) or 0) == 0 then return end
    local x, y, z = funcLuaCommand(VRFW.commands.GET_CTRL_CHARA_POS)
    if type(x) ~= "number" or type(z) ~= "number" then return end
    local gate, map, to_x, to_y, to_z, facing = VRFW.host.command(VRFW.commands.VRFW_MAP_WALK_AT, x, y, z, walk)
    local ok, why = true, nil
    if gate == "door" then
      ok, why = VRFW.field_walk.go(map, to_x, to_y, to_z, facing)
    elseif gate == "exit" then
      ok, why = VRFW.host.command(VRFW.commands.VRFW_FIELD_EXIT)
    end
    if ok ~= true then log(gate, "refused:", tostring(why)) end
  end

  -- frame-calls: only on a map with doors or exits while a field mode is on, and every EVERY frames: the engine has no
  -- event for a place the walker reaches
  VRFW.host.wrap("PostStep", function(post)
    return function(...)
      local r = table.pack(post(...))
      local ok, err = pcall(step)
      if not ok then log("step failed: " .. tostring(err)) end
      return table.unpack(r, 1, r.n)
    end
  end, { id = "VRFW.map_walk.PostStep" })
end
