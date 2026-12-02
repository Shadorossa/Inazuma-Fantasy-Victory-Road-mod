-- lua_patch.scope: every (wraps OnInit at load, in every menu)
-- VRFW › hand-over landing (docs/framework/modes-hub.md §46): the root menu a VRFW.reset.hand_over named, once it opens
-- with no game reset, logs that it landed and sets the game's VS menu state again when the hand-over asked for it
-- (InitState cleared the first VS flag on the way): a match started from it comes back to the VS root, as after the
-- title's Competition button. It runs after 005_vrfw_host.lua (file name order), which makes the VRFW.host it wraps
-- OnInit with: as 05_hand_over.lua it ran first, found no host and never landed (no landing line in any loader.log).
do
  local HERE = VRFW.host ~= nil and VRFW.host.script() or nil
  if HERE ~= nil then
    -- The logger is made at the first line logged: the library load only defines (library_guard G20).
    local logger
    local function log(...)
      logger = logger or VRFW.logger.new("VRFW hand-over")
      logger(...)
    end
    -- Clears the hand-over's marks and sets the VS menu state again when this menu is the one it named.
    local function land()
      local hand = VRFW.reset ~= nil and VRFW.reset.HAND_OVER or nil
      local target = hand ~= nil and VRFW.param.get_u32(hand.menu) or nil
      if target == nil or target ~= VRFW.ids.unsigned(VRFW.crc32(HERE)) then return end
      local vs = VRFW.param.has(hand.vs)
      VRFW.param.clear(hand.menu .. "_hi")
      VRFW.param.clear(hand.menu .. "_lo")
      VRFW.param.clear(hand.vs)
      if vs then VRFW.reset.vs_state(true) end
      log(HERE, "opened by the hand-over (no game reset)", vs and ": VS menu state set again" or "")
    end
    VRFW.host.wrap("OnInit", function(original)
      return function(...)
        local ok, err = pcall(land)
        if not ok then log(HERE, "hand-over landing failed:", tostring(err)) end
        return original(...)
      end
    end, { id = "VRFW.reset.hand_over.landing", stem = HERE })
  end
end
