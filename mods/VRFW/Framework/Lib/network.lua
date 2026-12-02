--- Library: whether the game has a network session up (hook Flow.IsNetworkSession of Interface/ModOptions/Features/flow.toml). Call: in a handler (not while the script loads).
local M = {}

--- The game's bool function that answers whether a network session (online or local) is up.
M.SESSION_HOOK = "Flow.IsNetworkSession"

--- True while a network session (online or local) is up, false while none is, nil when the game's answer cannot be read.
function M.session_up()
  local ok, up = pcall(VRFW.call, M.SESSION_HOOK)
  if not ok then
    return nil
  end
  return up
end

return M
