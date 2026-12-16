do
  local PLACES, PER_ROW = 12, 6
  local CARD_LAYER = 2819584150         -- universe02_03_chara_spirit
  local COUNT_PARAM = VRFW.menu_keys.PACK_RESULT_COUNT        -- the parameter store: how many cards
  local GET_FOCUS = VRFW.commands.FOCUS_INDEX          -- (layer) -> the focused instance
  local SET_FOCUS = VRFW.commands.SET_FOCUS          -- (layer, instance, on)
  local WRAP_GUARD = VRFW.commands.KEY_HELD
  local SOUND = 1917805374              -- (sound)
  local SOUND_MOVE = VRFW.name_ids.sy0005
  local KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT = VRFW.name_ids.icon_up, VRFW.name_ids.icon_down, VRFW.name_ids.icon_left, VRFW.name_ids.icon_right
  local CMD_LEFT, CMD_RIGHT = VRFW.name_ids.CMD_LEFT, VRFW.name_ids.CMD_RIGHT
  local cards = PLACES

  local init = OnInit
  local focus_changed = OnChangeFocus
  local move_cursor = UpdateSpiritIconMoveCursor

  if type(init) == "function" and type(focus_changed) == "function" and type(move_cursor) == "function" then
    OnInit = function(...)
      local count = VRFW.param.get(COUNT_PARAM)
      cards = (type(count) == "number" and count >= 1) and count or PLACES
      return init(...)
    end
    VRFW.host.record_wrapper(OnInit, init)

    OnChangeFocus = function(layer, ...)
      if layer == CARD_LAYER and cards < PLACES then
        local at = funcLuaMenuCommand(GET_FOCUS, layer)
        if type(at) == "number" and at >= cards then
          funcLuaMenuCommand(SET_FOCUS, layer, cards - 1, true)
          return
        end
      end
      return focus_changed(layer, ...)
    end
    VRFW.host.record_wrapper(OnChangeFocus, focus_changed)

    UpdateSpiritIconMoveCursor = function(key)
      if cards >= PLACES then
        return move_cursor(key)
      end
      local at = funcLuaMenuCommand(GET_FOCUS, CARD_LAYER)
      local to = at
      if key == KEY_UP then
        if at >= PER_ROW then
          to = at - PER_ROW
        end
      elseif key == KEY_DOWN then
        if at < PER_ROW and cards > PER_ROW then
          to = math.min(at + PER_ROW, cards - 1)
        end
      elseif key == KEY_LEFT then
        if at % PER_ROW == 0 then
          if funcLuaMenuCommand(WRAP_GUARD, CMD_LEFT) then
            return
          end
          to = math.min(at + PER_ROW - 1, cards - 1)
        else
          to = at - 1
        end
      elseif key == KEY_RIGHT then
        if (at + 1) % PER_ROW == 0 or at == cards - 1 then
          if funcLuaMenuCommand(WRAP_GUARD, CMD_RIGHT) then
            return
          end
          to = at - at % PER_ROW
        else
          to = at + 1
        end
      else
        return
      end
      if to ~= at then
        funcLuaMenuCommand(SET_FOCUS, CARD_LAYER, to, true)
        funcLuaCommand(SOUND, SOUND_MOVE)
      end
    end
  end
end
