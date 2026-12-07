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
  -- Diagnostic (owner census 2026-12-03 16:25:32: 0x25E47B45 still ~530 a second under the header's PostStep): when
  -- the gate opens STREAK_FRAMES writes in a row, one line per script in the session names the callbacks and layers
  -- that set it, and the layer / instance the retail function colours (its upvalues 2 and 3), so the log proves which
  -- callback runs every frame. No game call: the counts are kept in Lua, the line goes through the logger.
  local STREAK_FRAMES = 120
  local SCRIPT = type(VRFW.host.script) == "function" and VRFW.host.script() or nil
  local streak, setters = 0, {}
  local function note_setter(point, layer)
    local key = point .. " " .. (type(layer) == "number" and string.format("%08X", layer % 4294967296) or tostring(layer))
    setters[key] = (setters[key] or 0) + 1
  end
  local function colour_target(game_color)
    local d = VRFW.debug
    if type(d) ~= "table" or type(d.getupvalue) ~= "function" then
      return "unknown (no debug library)"
    end
    local _, layer = d.getupvalue(game_color, 2)
    local _, instance = d.getupvalue(game_color, 3)
    return string.format("%s instance %s", type(layer) == "number" and string.format("%08X", layer % 4294967296) or tostring(layer),
      tostring(instance))
  end
  local function report_streak(game_color)
    local list = {}
    for key, n in pairs(setters) do
      list[#list + 1] = { key, n }
    end
    table.sort(list, function(a, b) return a[2] > b[2] or (a[2] == b[2] and a[1] < b[1]) end)
    local parts = {}
    for i = 1, math.min(#list, 6) do
      parts[#parts + 1] = list[i][1] .. " x" .. list[i][2]
    end
    local log = VRFW.logger ~= nil and VRFW.logger.new("VRFW status_base_color") or nil
    if log ~= nil then
      log.once_in_session(tostring(SCRIPT), string.format(
        "%s: the status base colour was written %d frames in a row (a layer callback every frame); colours %s; set by: %s",
        tostring(SCRIPT), STREAK_FRAMES, colour_target(game_color), table.concat(parts, ", ")))
    end
  end
  for _, point in ipairs({ "OnSetupLayer", "OnOpenLayer", "OnOpenEndLayer", "OnChangeLayerGroup" }) do
    if type(rawget(_ENV, point)) == "function" then
      VRFW.host.wrap(point, function(game_callback)
        return function(...)
          due = true
          note_setter(point, (...))
          return game_callback(...)
        end
      end, { id = "VRFW.status_base_color." .. point })
    end
  end
  VRFW.host.wrap("UpdateFormationStatusBaseMatColor", function(game_color)
    return function(...)
      if not due then
        if streak > 0 then
          streak, setters = 0, {}
        end
        return
      end
      due = false
      streak = streak + 1
      if streak == STREAK_FRAMES then
        pcall(report_streak, game_color)
      end
      return game_color(...)
    end
  end, { id = "VRFW.status_base_color" })
end
