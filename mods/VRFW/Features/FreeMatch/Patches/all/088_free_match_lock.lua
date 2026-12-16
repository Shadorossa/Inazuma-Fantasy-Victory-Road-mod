-- lua_patch.scope: lazy
-- VRFW.free_match_lock: the retail lock rule of a free-match class, read by the list menu and by the class menu.
if VRFW.free_match_lock == nil then
  local L = {}
  -- retail commands whose names are not known
  local CLASS_STATE = 1984141647       -- menu (game, difficulty) -> has, the class's state (-1 none)
  local CHRONICLE_INFO = 2610596259    -- (game[, field]) -> has, the game's Chronicle slot (field 1: its event)

  --- Internal: True when class index c (0..3) of opponent `game` is locked by the retail rule.
  function L.retail_locked(game, story, c)
    local flag = true
    local ret, ret2 = funcLuaMenuCommand(CLASS_STATE, game, c + 6)
    if not ret then
      ret2 = -1
    end
    if ret2 == -1 then
      if story == 1 then
        if game == VRFW.name_ids.fbtl_free_001 then
          flag = false
        else
          local ok, sfi = funcLuaCommand(CHRONICLE_INFO, game)
          if ok then
            flag = not funcLuaCommand(VRFW.commands.GET_CHRONICLE_CLEAR_STATUS, sfi, c + 1)
          end
          local ok2, ev = funcLuaCommand(CHRONICLE_INFO, game, 1)
          if ok2 and ev > 0 then
            flag = false
          end
        end
      else
        flag = false
      end
    elseif ret2 == 0 then
      flag = false
    end
    return flag
  end

  --- Internal: Namespace of the free match lock helpers.
  VRFW.free_match_lock = L
end
