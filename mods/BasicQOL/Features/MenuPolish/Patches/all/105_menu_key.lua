-- lua_patch.scope: lazy

-- BasicQOL menu keys (BasicQOL.menu_key): whether a rebindable menu key is down, asked of the game (CMND_CHECK_INPUT_CMD)
-- at most once per key and per input news version (VRFW.input_news), never per frame: the first read of a key after the
-- version moved asks the game (in that frame or a later quiet one: the key cannot have changed since the news), every
-- other read answers the kept state. Answering an unasked key from an older version would be wrong (it may have moved).
-- Every BasicQOL menu, graft and event step reads its keys through it.
BasicQOL = BasicQOL or {}
if BasicQOL.menu_key == nil then
  local crc32 = VRFW.crc32
  local Key = {}
  BasicQOL.menu_key = Key

  -- The menu controls a key is asked on by default (a list screen runs MENU_CTRL_WITH_ANALOG_MOVE_FOCUS).
  local CONTROLS = { crc32("MENU_CTRL"), crc32("MENU_CTRL_WITH_ANALOG_MOVE_FOCUS") }
  -- The answers kept since the input news `news`: "<controls>:<key>" -> down.
  local kept, news = {}, nil

  --- BasicQOL.menu_key.held(key[, controls]): true while the key (a CMD_ hash) is down on any of `controls` (a constant list of control hashes; default the two menu controls); asks the game at most once per input news version. Call only from a callback.
  function Key.held(key, controls)
    local now = VRFW.input_news.version()
    if now ~= news then
      kept, news = {}, now
    end
    controls = controls or CONTROLS
    local id = tostring(controls) .. ":" .. tostring(key)
    local down = kept[id]
    if down == nil then
      down = false
      for _, control in ipairs(controls) do
        if VRFW.host.command(VRFW.commands.CHECK_INPUT_CMD, control, key) == true then
          down = true
          break
        end
      end
      kept[id] = down
    end
    return down
  end

  --- BasicQOL.menu_key.new_press([controls]): a press tracker; answers a table with pressed(key), true on the frame
  --- the key goes down (once per press), and reset(), after which a key still down is no press.
  function Key.new_press(controls)
    local was = {}
    local T = {}
    function T.pressed(key)
      local down = Key.held(key, controls)
      local press = down and not was[key]
      was[key] = down
      return press
    end
    function T.reset()
      was = setmetatable({}, { __index = function() return true end })
    end
    return T
  end
end
