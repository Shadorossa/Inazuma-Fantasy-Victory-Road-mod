-- VRFW pass scramble prompts (soccer_constant_menu, soccer_battle_constant_menu): while a pass scramble's window is
-- open for the local human side, one row per option of the layer vrfw_pass_scramble_text: the advantage arrow (green =
-- the passer side wins that option on the stats with the players where they stand now, red = it loses), the button
-- glyph and the label; the picked row is larger. The answers come from CMND_VRFW_PASS_SCRAMBLE_HUD(index), the places
-- and colours from options.toml [config.pass_scramble_hud]. No pause and no input: the press itself is read in Rust.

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
      win_colour = get("win_colour", 0), lose_colour = get("lose_colour", 0),
      win_mark = get("win_mark", ""), lose_mark = get("lose_mark", ""),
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

-- Draws row `instance`: its text, its colour, its place and its size.
function PassScrambleHud.Draw(instance, glyph, label_crc, wins, picked)
  local c = PassScrambleHud.Config()
  local L, node = pass_scramble_hud.LAYER, pass_scramble_hud.TEXT_NODE
  local text = (wins and c.win_mark or c.lose_mark) .. " " .. glyph .. " " .. PassScrambleHud.Label(label_crc)
  local key = text .. (picked and "*" or "")
  if pass_scramble_hud.shown[instance] == key then
    return
  end
  local scale = picked and c.picked_scale or c.scale
  VRFW.host.menu_command(@crc:CMND_SET_MENU_TEXT_STRING@, L, node, text, instance)
  VRFW.host.menu_command(VRFW.commands.TEXT_COLOUR, L, instance, node, true, wins and c.win_colour or c.lose_colour)
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_SCALE@, L, scale, scale, 1, instance)
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_POS@, L, c.x, c.y - instance * c.row_gap, 0, instance)
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, L, instance, true)
  pass_scramble_hud.shown[instance] = key
end

-- One HUD frame: every row asks its option; an open window shows them, else they hide.
function PassScrambleHud.Step()
  local rows = PassScrambleHud.Rows()
  if rows == 0 then
    PassScrambleHud.Why("prompt layer not created")
    return
  end
  local any = false
  for instance = 0, rows - 1 do
    local ok, glyph, label_crc, wins, picked = VRFW.host.command(@crc:CMND_VRFW_PASS_SCRAMBLE_HUD@, instance)
    if ok == true and type(glyph) == "string" and type(label_crc) == "number" then
      PassScrambleHud.Draw(instance, glyph, label_crc, wins == true, picked == true)
      any = true
    else
      PassScrambleHud.Hide(instance)
    end
  end
  PassScrambleHud.Why(any and "window open" or "no window")
end

-- Runs every frame of the match HUD.
@HUD_FRAME@
VRFW.hud_frame.on(function() PassScrambleHud.Step() end)
