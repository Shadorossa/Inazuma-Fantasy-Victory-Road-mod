-- VRFW pass scramble control guide (soccer_constant_menu, soccer_battle_constant_menu): while a pass scramble's window
-- is open for a local human side, one row per guide line of the layer vrfw_pass_scramble_text (the passer side: the
-- aim hint and its options; the defending side: its marks), each the button glyph and the label, the picked row larger
-- and in picked_colour, and under them a time bar of the window still to run. The answers come from
-- CMND_VRFW_PASS_SCRAMBLE_HUD(index), asked only when the menu feed VRFW.pass_scramble_hud changed (the window opens,
-- a press, the aim, the time bar's share, the close); the places, colours and bar from options.toml
-- [config.pass_scramble_hud]. No pause and no input: the presses and the stick are read in Rust.

-- one local for the whole block (the chunk's local budget is shared)
local pass_scramble_hud = {
  LAYER = @crc:vrfw_pass_scramble_text@,
  -- the cmn03_01 back button's text box: its text node and the plates kept hidden
  TEXT_NODE = @crc:_text_cmd_back01@,
  HIDDEN_MESHES = {@crc:_cmd_back_base01@, @crc:_cmd_back_base01_add@},
  config = nil,                       -- options.toml [config.pass_scramble_hud], read at the first frame
  rows = nil,                         -- the layer's instances (0 until it is created)
  shown = {},                         -- per instance: the text it shows (nil = hidden)
  labels = {},                        -- text crc -> its text in the game's language
  why = nil,
  FEED = "VRFW.feed:VRFW.pass_scramble_hud",
  FEED_SHARE = 4,                     -- the feed's numbers: passer, aimed, picked row, share left (none = no window)
  listened = false,                   -- the feed subscription was asked (once per VM)
  deaf = false,                       -- no feed reaches this VM: every frame asks, as without the feed
  dirty = true,                       -- news the rows do not show yet (the first frames: the layer's rows to hide)
  share = nil,                        -- the feed's share left, nil without a window
}

local PassScrambleHud = {}            -- this block's functions

function PassScrambleHud.Log(...)
  pass_scramble_hud.logger = pass_scramble_hud.logger or VRFW.logger.new("VRFW pass scramble hud:", VRFW.logger.FEW_LINES)
  pass_scramble_hud.logger(...)
end

-- the step's state, one line per change
function PassScrambleHud.Why(why)
  if pass_scramble_hud.why ~= why then
    pass_scramble_hud.why = why
    PassScrambleHud.Log("step", why)
  end
end

-- options.toml [config.pass_scramble_hud], read once
function PassScrambleHud.Config()
  if pass_scramble_hud.config == nil then
    local function get(key, default)
      local value = VRFW.host.command(@crc:CMND_VRFW_CONFIG_GET@, "VRFW", "pass_scramble_hud." .. key)
      if type(value) ~= type(default) then
        PassScrambleHud.Log("options.toml [config.pass_scramble_hud]", key, "missing:", default, "is used")
        return default
      end
      return value
    end
    pass_scramble_hud.config = {
      x = get("x", 0), y = get("y", 0), row_gap = get("row_gap", 0),
      scale = get("scale", 1), picked_scale = get("picked_scale", 1),
      colour = get("colour", 0xFFFFFF), picked_colour = get("picked_colour", 0xFFFFFF),
      bar_cells = get("bar_cells", 10), bar_full = get("bar_full", "#"), bar_empty = get("bar_empty", "-"),
      bar_colour = get("bar_colour", 0xFFFFFF),
    }
  end
  return pass_scramble_hud.config
end

-- The layer's instance count, measured once it exists (0 before).
function PassScrambleHud.Rows()
  if pass_scramble_hud.rows == nil or pass_scramble_hud.rows == 0 then
    local n = VRFW.host.menu_command(VRFW.commands.GET_CREATE_LAYER_NUM, pass_scramble_hud.LAYER)
    pass_scramble_hud.rows = type(n) == "number" and n or 0
    if pass_scramble_hud.rows > 0 then
      for instance = 0, pass_scramble_hud.rows - 1 do
        for _, mesh in ipairs(pass_scramble_hud.HIDDEN_MESHES) do
          VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, pass_scramble_hud.LAYER, mesh, false, instance)
        end
        VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, pass_scramble_hud.LAYER, instance, false)
      end
      PassScrambleHud.Log("prompt layer open:", pass_scramble_hud.rows, "rows")
    end
  end
  return pass_scramble_hud.rows
end

-- The text of a text crc in the game's language (the crc itself when the game has no such text).
function PassScrambleHud.Label(crc)
  local t = pass_scramble_hud.labels[crc]
  if t == nil then
    local s = VRFW.host.command(VRFW.commands.TEXT_GET, crc)
    t = (type(s) == "string" and s ~= "") and s or tostring(crc)
    pass_scramble_hud.labels[crc] = t
  end
  return t
end

function PassScrambleHud.Hide(instance)
  if pass_scramble_hud.shown[instance] ~= nil then
    pass_scramble_hud.shown[instance] = nil
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, pass_scramble_hud.LAYER, instance, false)
  end
end

-- Draws row `instance` with `text` in `colour` at `scale`; `key` = what it shows (redrawn only on a change).
function PassScrambleHud.Put(instance, text, colour, scale, key)
  if pass_scramble_hud.shown[instance] == key then
    return
  end
  local c = PassScrambleHud.Config()
  local L, node = pass_scramble_hud.LAYER, pass_scramble_hud.TEXT_NODE
  VRFW.host.menu_command(@crc:CMND_SET_MENU_TEXT_STRING@, L, node, text, instance)
  VRFW.host.menu_command(VRFW.commands.TEXT_COLOUR, L, instance, node, true, VRFW.text_colour(colour))
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_SCALE@, L, scale, scale, 1, instance)
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_POS@, L, c.x, c.y - instance * c.row_gap, 0, instance)
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, L, instance, true)
  pass_scramble_hud.shown[instance] = key
end

-- A guide row: the glyph (none for a row without a button) and the label; the picked row larger, in picked_colour.
function PassScrambleHud.Draw(instance, glyph, label_crc, picked)
  local c = PassScrambleHud.Config()
  local label = PassScrambleHud.Label(label_crc)
  local text = glyph ~= "" and (glyph .. " " .. label) or label
  PassScrambleHud.Put(instance, text, picked and c.picked_colour or c.colour, picked and c.picked_scale or c.scale,
    text .. (picked and "*" or ""))
end

-- The time bar: bar_cells cells, the share of the window still to run full.
function PassScrambleHud.Bar(instance, share)
  local c = PassScrambleHud.Config()
  local cells = math.max(1, math.floor(c.bar_cells))
  local full = math.max(0, math.min(cells, math.floor(share * cells + 0.5)))
  local text = string.rep(c.bar_full, full) .. string.rep(c.bar_empty, cells - full)
  PassScrambleHud.Put(instance, text, c.bar_colour, c.scale, text)
end

-- The feed's delivery: the window's guide changed (no numbers: no window for the local viewer).
function PassScrambleHud.Feed(...)
  local share = select(pass_scramble_hud.FEED_SHARE, ...)
  pass_scramble_hud.share = type(share) == "number" and share or nil
  pass_scramble_hud.dirty = true
end

-- Subscribes this VM to the feed once; a VM no feed reaches asks every frame.
function PassScrambleHud.Listen()
  local h = pass_scramble_hud
  h.listened = true
  local events = VRFW.menu_event
  local owner = "VRFW.pass_scramble_hud@" .. tostring(h):gsub("^table: ", "")
  local ok, why = false, nil
  if events ~= nil then
    ok, why = events.on(h.FEED, 0, owner, PassScrambleHud.Feed, function() h.dirty = true end)
  end
  if not ok and why ~= (events ~= nil and events.LATER or nil) then
    h.deaf = true
    PassScrambleHud.Log("no menu feed reaches this menu: the guide asks every frame")
  end
end

-- One draw: the rows ask their guide line; the first row without one shows the time bar; the rest hide. Answers false
-- while the layer is not created (asked again next frame).
function PassScrambleHud.Refresh()
  local rows = PassScrambleHud.Rows()
  if rows == 0 then
    PassScrambleHud.Why("prompt layer not created")
    return false
  end
  local window = pass_scramble_hud.deaf or pass_scramble_hud.share ~= nil
  local shown, share = 0, pass_scramble_hud.share
  for instance = 0, rows - 1 do
    local ok, glyph, label_crc, picked, left = false, nil, nil, nil, nil
    if window then
      ok, glyph, label_crc, picked, left = VRFW.host.command(@crc:CMND_VRFW_PASS_SCRAMBLE_HUD@, instance)
    end
    if ok == true and type(glyph) == "string" and type(label_crc) == "number" then
      PassScrambleHud.Draw(instance, glyph, label_crc, picked == true)
      shown = shown + 1
      if pass_scramble_hud.deaf and type(left) == "number" then
        share = left
      end
    elseif shown > 0 and instance == shown and share ~= nil then
      PassScrambleHud.Bar(instance, share)
    else
      PassScrambleHud.Hide(instance)
    end
  end
  if shown > 0 and shown >= rows then
    PassScrambleHud.Why("more guide rows than the layer holds: no time bar")
  else
    PassScrambleHud.Why(shown > 0 and "window open" or "no window")
  end
  return true
end

-- One HUD frame: idle frames return at once; feed news (or every frame in a VM no feed reaches) draws.
function PassScrambleHud.Step()
  local h = pass_scramble_hud
  if not h.listened then
    PassScrambleHud.Listen()
  end
  if not (h.dirty or h.deaf) then
    return
  end
  h.dirty = not PassScrambleHud.Refresh()
end

-- Runs on the match HUD's frames.
@HUD_FRAME@
-- frame-calls: an idle frame returns on the dirty flag the feed VRFW.pass_scramble_hud sets; only news draws
VRFW.hud_frame.on(function() PassScrambleHud.Step() end)
