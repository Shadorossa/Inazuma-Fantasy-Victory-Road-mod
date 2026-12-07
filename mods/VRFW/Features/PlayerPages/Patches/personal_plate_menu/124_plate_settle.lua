-- The plate follows a bank's cursor without a full redraw per cursor step. A bank hands the plate every focused card
-- (UpdateCharaStHdlPersonalPlateFromCharaBank); each hand-over redraws the whole plate (header, pages, move rows,
-- chart, badges, model): about 5 k game commands, and a fast cursor sent one every few frames (owner log 2026-12-03:
-- 9-17 fps for 8 s, bursts of 5-17 k commands a frame while paging the Player Bank). Now a hand-over after a quiet
-- cursor draws at once; the ones that follow within VRFW.plate_settle.FRAMES frames are held, and only the last card is
-- drawn once the cursor rests that long. The plate's own input, a page change from the bank and another screen's
-- hand-over draw the held card first or drop it; closing the menu drops it. A redraw runs inside VRFW.param.held, so
-- the parameters its parts read many times (plate team, slot, card, handle) are asked once. Definitions only at load.
if VRFW.plate_settle == nil and VRFW.host.stem() ~= nil then
  local STEM = VRFW.host.stem()
  local S = {}
  --- Advanced: Namespace of the plate's cursor settle: FRAMES (frames the bank's cursor rests before a held card is drawn).
  VRFW.plate_settle = S
  --- Advanced: frames the bank's cursor must rest before the last held card is drawn.
  S.FRAMES = 6
  --- Internal: the held hand-over (its arguments, packed), or nil.
  S.pending = nil
  --- Internal: frames left in the current settle window (0 = the cursor rests; the next hand-over draws at once).
  S.window = 0
  local replaying = false

  local function draw(nxt, ...)
    return VRFW.param.held(nxt, ...)
  end

  --- Internal: draws the held card now (no-op when none).
  function S.flush()
    local p = S.pending
    if p == nil then
      return
    end
    S.pending = nil
    local game = _ENV.UpdateCharaStHdlPersonalPlateFromCharaBank
    if type(game) ~= "function" then
      return
    end
    replaying = true
    local ok, err = pcall(draw, game, table.unpack(p, 1, p.n))
    replaying = false
    if not ok then
      pcall(funcLuaCommand, VRFW.commands.VRFW_LOG, "VRFW plate settle", "held card draw failed: " .. tostring(err))
    end
  end

  VRFW.host.on(STEM, "UpdateCharaStHdlPersonalPlateFromCharaBank", {id = "VRFW.plate_settle.hold", phase = "around",
    priority = -1000, fn = function(nxt, card, ...)
      if replaying then
        return nxt(card, ...)
      end
      if type(card) ~= "number" or card == 0 then   -- the empty card (a bank's release): at once, nothing held
        S.pending, S.window = nil, 0
        return nxt(card, ...)
      end
      local quiet = S.window == 0
      S.window = S.FRAMES
      if quiet then
        S.pending = nil
        return draw(nxt, card, ...)
      end
      S.pending = table.pack(card, ...)
    end})

  -- after the game's frame: a rested cursor draws the held card
  VRFW.host.on(STEM, "Step", {id = "VRFW.plate_settle.step", phase = "after", fn = function()
    if S.window > 0 then
      S.window = S.window - 1
      if S.window == 0 then
        S.flush()
      end
    end
  end})

  -- the bank's page change reads the plate's card: the held card first
  VRFW.host.on(STEM, "SetPersonalPlatePageFromCharaBank", {id = "VRFW.plate_settle.page", phase = "before",
    fn = function() S.flush() end})
  -- the plate's own input acts on the shown card: the held card first
  for _, point in ipairs({"OnEnter", "OnDecideFocus", "OnFunction", "OnChangeFocus"}) do
    VRFW.host.on(STEM, point, {id = "VRFW.plate_settle.input", phase = "before", fn = function() S.flush() end})
  end
  -- another screen hands the plate its own card: the held one is stale
  VRFW.host.on(STEM, "UpdateCharaStHdlPersonalPlate", {id = "VRFW.plate_settle.other", phase = "before",
    fn = function() S.pending, S.window = nil, 0 end})
  VRFW.host.on(STEM, "FinalizeMenu", {id = "VRFW.plate_settle.close", phase = "before",
    fn = function() S.pending, S.window = nil, 0 end, create = true})
end
