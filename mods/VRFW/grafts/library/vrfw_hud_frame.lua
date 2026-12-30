-- Advanced: VRFW hud:frame
VRFW.hud_frame = VRFW.hud_frame or {}
if UpdateScoreboardKeeperHp == nil or UpdateScoreboardKeeperHp ~= VRFW.hud_frame.wrapper then
  local previous = UpdateScoreboardKeeperHp
  if VRFW.hud_frame.game == nil and type(previous) == "function" then
    --- Internal: the game's function under the frame hook; a patch that replaces it here leaves the subscribers alone.
    VRFW.hud_frame.game = previous
    previous = function(...)
      return VRFW.hud_frame.game(...)
    end
  end
  local list = {}
  --- Internal: List of the functions run on every HUD frame after the previous hook.
  VRFW.hud_frame.subscribers = list
  -- Runs every subscriber and hands the previous hook's results on (no table: it runs every frame).
  local function after(...)
    for i = 1, #list do
      pcall(list[i])
    end
    return ...
  end
  --- Internal: Runs the previous frame hook, then every subscriber; answers the previous hook's results.
  VRFW.hud_frame.wrapper = function(...)
    if type(previous) == "function" then
      return after(previous(...))
    end
    return after()
  end
  UpdateScoreboardKeeperHp = VRFW.hud_frame.wrapper
  --- Advanced: Adds f to the functions called every HUD frame.
  VRFW.hud_frame.on = function(f)
    if type(f) == "function" then
      VRFW.hud_frame.subscribers[#VRFW.hud_frame.subscribers + 1] = f
    end
  end
end
