-- VRFW route_chains BEGIN (vrfw_chain_board_menu) instead of its command menu
VRFW.route_chains = VRFW.route_chains or {}
VRFW.route_chains.map = nil     -- save slot -> {board, slot} of every chain node (built on first use)
VRFW.route_chains.CMD_MENU = 1193383590 --[[vs_route_town_command_select_menu]]

function VRFW.route_chains.log(...)
  if PRINT ~= nil then
    pcall(PRINT, "VRFW.route_chains.map", ...)
  end
end

function VRFW.route_chains.load()
  if VRFW.route_chains.map ~= nil then
    return VRFW.route_chains.map
  end
  VRFW.route_chains.map = {}
  if VRFW.chain == nil or (VRFW.route_nodes == nil or VRFW.route_nodes.load == nil) then
    VRFW.route_chains.log("no VRFW.chain / route nodes in this VM: chain nodes open their command menu")
    return VRFW.route_chains.map
  end
  for _, node in ipairs(VRFW.route_nodes.load().nodes) do
    local b, slot = VRFW.chain.of_piece(node.piece)
    if b ~= nil then
      -- Handles a chain hub (Kind = "chain_hub").
      local hub = (node.hub ~= nil and #node.hub > 0 and VRFW.chain.hub ~= nil) and VRFW.chain.hub(node.slot) or nil
      VRFW.route_chains.map[node.slot] = {board = b, slot = node.slot, diffs = node.diffs, hub = hub}
      VRFW.route_chains.log("node slot", node.slot, "chain", b.key, "tiles", #b.tiles, "hub", hub ~= nil and #hub or 0)
    end
  end
  return VRFW.route_chains.map
end

-- the chain node of board piece index `idx` (nil = a plain piece)
function VRFW.route_chains.of(idx)
  if idx == nil or idx < 0 then
    return nil
  end
  local ok, sfi = funcLuaCommand(VRFW.commands.PIECE_INFO, idx, 6)
  if not ok then
    return nil
  end
  return VRFW.route_chains.load()[sfi]
end

-- Returns the menu for OpenCommandSelect.
function VRFW.route_chains.menu_for(idx)
  local n = VRFW.route_chains.of(idx)
  if n == nil then
    return VRFW.route_chains.CMD_MENU
  end
  VRFW.param.clear(VRFW.chain.P_PICK)
  VRFW.param.clear(VRFW.chain.P_CHAIN)
  VRFW.param.clear(VRFW.chain.P_HUB)
  VRFW.param.clear(VRFW.chain.P_PICK_CHAIN)
  VRFW.param.set(VRFW.chain.P_CHAIN, n.board.i)
  if n.hub ~= nil then
    VRFW.param.set(VRFW.chain.P_HUB, n.slot)
    VRFW.route_chains.log("open hub", n.slot, "chains", #n.hub, "piece", idx)
  else
    VRFW.route_chains.log("open board", n.board.key, "piece", idx, "slot", n.slot, "state", VRFW.chain.state(n.board))
  end
  return VRFW.chain.MENU
end

-- The Chronicle board's own footer (button guides) and the piece's title banner are hidden while the full-screen chain board is up.
VRFW.route_chains.HIDDEN = false
function VRFW.route_chains.parent_ui(menu, show)
  if menu ~= nil and (VRFW.chain == nil or menu ~= VRFW.chain.MENU) then
    return
  end
  if not show then
    VRFW.route_chains.HIDDEN = true
  elseif not VRFW.route_chains.HIDDEN then
    return
  else
    VRFW.route_chains.HIDDEN = false
  end
  for _, l in ipairs({@crc:mainmenu01_06_base_button_guide@, 9396745 --[[mainmenu01_07_button_guide]],
                      @crc:rpg00_05_menu_button_guide@, @crc:vsroute02_03_gametitle@}) do
    pcall(funcLuaMenuCommand, VRFW.commands.LAYER_VISIBLE_ALL, l, show)
  end
  if not show then
    VRFW.route_chains.new_icon(false)
  end
end

-- The board's retail "new" badge cmn01_12_new_icon (draw priority 999) is never placed by the board's script.
VRFW.route_chains.NEW_SEEN = nil
function VRFW.route_chains.new_icon(show)
  local L = 2505232397 --[[cmn01_12_new_icon]]
  if not show then
    local okN, n = pcall(funcLuaMenuCommand, @crc:CMND_GET_CREATE_LAYER_NUM@, L)
    VRFW.route_chains.NEW_SEEN = {}
    for i = 0, (okN and tonumber(n) or 0) - 1 do
      local okV, v = pcall(funcLuaMenuCommand, @crc:CMND_IS_LAYER_VISIBLE@, L, i)
      VRFW.route_chains.NEW_SEEN[i] = okV and v == true
      pcall(funcLuaMenuCommand, @crc:CMND_SET_LAYER_VISIBLE@, L, i, false)
    end
    VRFW.route_chains.log("new badge hidden", okN and n or "?")
  elseif VRFW.route_chains.NEW_SEEN ~= nil then
    for i, v in pairs(VRFW.route_chains.NEW_SEEN) do
      pcall(funcLuaMenuCommand, @crc:CMND_SET_LAYER_VISIBLE@, L, i, v)
    end
    VRFW.route_chains.NEW_SEEN = nil
  end
end

-- An instance of the badge set up, opened or shown since the last pass: the next Step hides it again.
function VRFW.route_chains.new_icon_touched(layer)
  if layer == @crc:cmn01_12_new_icon@ then
    VRFW.route_chains.NEW_DUE = true
  end
end

-- The events that can show the badge: its instances' setup and open, and a show of it from this script (this pass's
-- own hides are no news).
function VRFW.route_chains.new_icon_watch()
  if VRFW.route_chains.NEW_WATCHED or VRFW.host == nil then
    return
  end
  VRFW.route_chains.NEW_WATCHED = true
  for _, point in ipairs({"OnSetupLayer", "OnOpenLayer"}) do
    VRFW.host.on("vs_route_town_menu", point, {id = "VRFW.route_chains.new_icon_" .. point, phase = "after",
      create = true, fn = function(_, layer)
        VRFW.route_chains.new_icon_touched(layer)
      end})
  end
  VRFW.host.hook_command({@crc:CMND_SET_LAYER_VISIBLE@, VRFW.commands.LAYER_VISIBLE_ALL},
    function(nxt, id, layer, a, b, ...)
      local r = table.pack(nxt(id, layer, a, b, ...))
      local on = id == @crc:CMND_SET_LAYER_VISIBLE@ and b or a
      if on == true then
        VRFW.route_chains.new_icon_touched(layer)
      end
      return table.unpack(r, 1, r.n)
    end, "VRFW.route_chains.new_icon", {menu = true})
end

-- Keeps the same badge hidden on the whole Chronicle board, under any of its menus: a pass after a badge event
-- (new_icon_touched) or a menu opening or closing anywhere (VRFW.menu.presence); a quiet Step asks nothing. Until
-- 2026-12-05 every Step counted the instances and hid each again (owner log: ~45,000 commands on the board).
function VRFW.route_chains.new_icon_step()
  if VRFW.route_chains.NEW_SEEN == nil then
    VRFW.route_chains.new_icon(false)
    VRFW.route_chains.new_icon_watch()
    return
  end
  local presence = VRFW.menu ~= nil and VRFW.menu.presence or nil
  local version = presence ~= nil and presence.version() or nil
  if version ~= nil and version == VRFW.route_chains.NEW_VERSION and not VRFW.route_chains.NEW_DUE then
    return
  end
  VRFW.route_chains.NEW_VERSION, VRFW.route_chains.NEW_DUE = version, false
  local L = 2505232397 --[[cmn01_12_new_icon]]
  local okN, n = pcall(funcLuaMenuCommand, @crc:CMND_GET_CREATE_LAYER_NUM@, L)
  for i = 0, (okN and tonumber(n) or 0) - 1 do
    if VRFW.route_chains.NEW_SEEN[i] == nil then
      local okV, v = pcall(funcLuaMenuCommand, @crc:CMND_IS_LAYER_VISIBLE@, L, i)
      VRFW.route_chains.NEW_SEEN[i] = okV and v == true
    end
    pcall(funcLuaMenuCommand, @crc:CMND_SET_LAYER_VISIBLE@, L, i, false)
  end
end

function VRFW.route_chains.balloon_face(idx)
  if VRFW.gacha ~= nil and VRFW.gacha.is_piece ~= nil and VRFW.gacha.is_piece(idx) then
    return false
  end
  if VRFW.node_menu ~= nil and VRFW.node_menu.is_piece ~= nil and VRFW.node_menu.is_piece(idx) then
    return false -- a node menu (framework node menus): its team is a placeholder too
  end
  return VRFW.route_chains.of(idx) == nil
end

-- Runs after the chain board closed.
function VRFW.route_chains.picked(idx)
  local n = VRFW.route_chains.of(idx)
  if n == nil then
    return nil
  end
  VRFW.route_chains.parent_ui(nil, true)
  local t = 0
  if VRFW.param.has(VRFW.chain.P_PICK) then
    t = VRFW.param.get(VRFW.chain.P_PICK) or 0
    VRFW.param.clear(VRFW.chain.P_PICK)
  end
  -- Handles a hub.
  local b = n.board
  if n.hub ~= nil then
    b = nil
    if VRFW.param.has(VRFW.chain.P_PICK_CHAIN) then
      b = VRFW.chain.board((VRFW.param.get(VRFW.chain.P_PICK_CHAIN) or 0) - 1)
      VRFW.param.clear(VRFW.chain.P_PICK_CHAIN)
    end
    if b == nil then
      VRFW.route_chains.log("hub closed", n.slot, "pick", t)
      return nil
    end
  end
  local tile = b.tiles[t]
  if tile == nil or tile.kind ~= "match" or tile.game == 0 then
    VRFW.route_chains.log("board closed", b.key, "pick", t)
    return nil
  end
  VRFW.chain.set_pending(b, t, n.slot)
  local difficulty = tile.difficulty
  if VRFW.param.has(VRFW.chain.P_SUPPLIED) then
    VRFW.param.clear(VRFW.chain.P_SUPPLIED)
    difficulty = VRFW.match_challenge.supply_row(tile.game, tile.difficulty) or difficulty
  end
  -- the rival level floor (chain-board.md §2e): the rival may play above the tile's Level
  local level = VRFW.chain.raise_rival(b, t, difficulty)
  VRFW.route_chains.log("launch", b.key, tile.id, "game", tile.game, "difficulty", difficulty, "level", level, "tile level", tile.level, "supplied", difficulty ~= tile.difficulty)
  return tile.game, difficulty
end

-- Returns the rank of the match just won.
function VRFW.route_chains.rank()
  if (VRFW.route_board ~= nil and VRFW.route_board.match_rank ~= nil) then
    return VRFW.route_board.match_rank()
  end
  return 1, -1, -1
end

function VRFW.route_chains.after_match()
  if VRFW.chain == nil then
    return
  end
  local key, t, slot = VRFW.chain.pending()
  if key == nil then
    return
  end
  VRFW.chain.clear_pending()
  local BACK_FROM_MATCH_BIT, MATCH_WON_BIT = 1388584433, 2046383450   -- the retail temp bits the match leaves
  local back = funcLuaCommand(@crc:CMND_GET_TEMP_BIT_FLAG@, BACK_FROM_MATCH_BIT)
  local won = funcLuaCommand(@crc:CMND_GET_TEMP_BIT_FLAG@, MATCH_WON_BIT)
  -- the result is the chain's, never the node piece's: the retail result handling after this call takes a set «won»
  -- bit as a win of the piece's row (its clear, VRFW.route_board.clear, the route rank), so it goes off before
  -- anything below can return or fail (owner log 2026-12-02: a chain tile's rank S cleared the node's Heroic row)
  funcLuaCommand(@crc:CMND_SET_TEMP_BIT_FLAG@, MATCH_WON_BIT, false)
  local n = VRFW.route_chains.load()[slot]
  local b = (n ~= nil and n.board.key == key) and n.board or VRFW.chain.by_key(key)   -- a hub: the pending tile's chain
  if not back or b == nil or b.tiles[t] == nil then
    VRFW.route_chains.log("pending dropped", key, t, slot, "back", back)
    return
  end
  -- back on the board after a chain match (won or lost): the chain board opens again once the board is idle
  VRFW.route_chains.reopen_arm(slot)
  if not won then
    VRFW.route_chains.log("result", key, b.tiles[t].id, "not won: retry it")
    return
  end
  local rank, f, a = VRFW.route_chains.rank()
  if rank == nil then
    -- Handles the case where no declared rank holds (a mod's ranks need more).
    local list = VRFW.match_rank ~= nil and VRFW.match_rank.list() or {}
    rank = list[#list] and list[#list].id or "B"
  end
  local best = VRFW.chain.win(b, t, rank)
  local complete = VRFW.chain.complete(b)
  VRFW.route_chains.log("result", key, b.tiles[t].id, "score", f, a, "rank", rank, "best", best, "complete", complete, "chain rank", VRFW.chain.average(b))
  if n ~= nil and n.hub ~= nil then
    complete = VRFW.chain.hub_complete(n.hub)   -- a hub's piece clears once every chain of it is complete
  end
  if complete and n ~= nil then
    local d = (n.diffs and n.diffs[1]) or 4
    if not funcLuaCommand(@crc:CMND_GET_CHRONICLE_CLEAR_STATUS@, n.slot, d) then
      funcLuaCommand(@crc:CMND_SET_CHRONICLE_CLEAR_STATUS@, n.slot, true, d)
      VRFW.route_chains.log("chain cleared: node slot", n.slot, "difficulty", d)
    end
  end
end

-- Save repair, once per save (chain-board.md §5c): before 2026-12-02 a chain match's result could reach the retail
-- result handling as a win of the node piece (after_match turned the «won» bit off too late), which cleared the node's
-- row while its chain was not complete and recorded a route rank for the node. A chain node has no route rank of its
-- own (its badge is its chain's average) and its clear is set only by after_match once the chain is complete, so on
-- every chain node: the keys route_rank.<slot>.<difficulty> go, and the clear of each of its difficulties goes while its
-- chain (a hub: every chain of it) is not complete. A Lua step, not a data migration: the chain nodes' slots exist only
-- at run time (VRFW.route_chains.load, from the build's route nodes), and the clear lives in the game's save, which only
-- the game's commands reach (owner 2026-12-02). The done mark, the key deletions and the clears are committed together
-- with the game's next save, so a session left without saving runs it again.
VRFW.route_chains.REPAIR_KEY = "route_chains.node_clears_repaired"

function VRFW.route_chains.repair_nodes()
  if VRFW.chain == nil or VRFW.route_rank == nil then
    return
  end
  local C = VRFW.commands
  local logger = VRFW.logger.new("VRFW route_chains repair")
  local ok, done = VRFW.host.try_command(C.VRFW_SAVE_GET, "VRFW", VRFW.route_chains.REPAIR_KEY, "")
  if not ok then
    logger.warn("save service not answering: the chain node repair waits for the next board open", tostring(done))
    return
  end
  if done == "1" then
    return
  end
  local ranks, clears = 0, 0
  for slot, n in pairs(VRFW.route_chains.load()) do
    local complete
    if n.hub ~= nil then
      complete = VRFW.chain.hub_complete(n.hub)
    else
      complete = VRFW.chain.complete(n.board)
    end
    for _, d in ipairs(n.diffs or {}) do
      local key = VRFW.route_rank.key(slot, d)
      if key ~= nil and funcLuaCommand(C.VRFW_SAVE_DEL, "VRFW", key) == true then
        ranks = ranks + 1
        logger("node slot", slot, "difficulty", d, "route rank removed (", key, ")")
      end
      if not complete and funcLuaCommand(@crc:CMND_GET_CHRONICLE_CLEAR_STATUS@, slot, d) then
        funcLuaCommand(@crc:CMND_SET_CHRONICLE_CLEAR_STATUS@, slot, false, d)
        clears = clears + 1
        logger("node slot", slot, "difficulty", d, "clear removed: chain", n.board.key, "not complete")
      end
    end
  end
  funcLuaCommand(C.VRFW_SAVE_SET, "VRFW", VRFW.route_chains.REPAIR_KEY, "1", 0)
  logger("chain nodes repaired:", ranks, "route rank(s) and", clears, "clear(s) removed; done for this save")
end

-- Reopening the chain board after a chain match (chain-board.md §5b): armed by after_match, run from Step once the
-- Chronicle board is idle (state 0, no fade, no move / effect coroutine, the cursor and the character on the chain
-- node) for REOPEN_SETTLE frames in a row, as Accept on the node would (ScrollToPiece + OpenCommandSelect).
VRFW.route_chains.REOPEN = nil
VRFW.route_chains.REOPEN_SETTLE = 20     -- idle frames before the board opens again
VRFW.route_chains.REOPEN_TIMEOUT = 900   -- frames after which a reopen that never found the board idle is dropped

function VRFW.route_chains.reopen_arm(slot)
  VRFW.route_chains.REOPEN = {slot = slot, frames = 0, idle = 0}
  VRFW.route_chains.log("reopen armed: node slot", slot)
end

-- True while the Chronicle board waits for input on the chain node of `slot`.
function VRFW.route_chains.board_idle(slot)
  if n21 ~= 0 or not flag2 or flag6 or l2 ~= nil or l3 ~= nil or l4 ~= nil or l5 ~= nil or l6 ~= nil or l7 ~= nil then
    return false
  end
  if BrightIsFade() or MenuIsFade() or n11 == nil or n11 < 0 or n11 ~= n14 then
    return false
  end
  if VRFW.chain ~= nil and funcLuaMenuCommand(@crc:CMND_IS_EXIST_MENU_OBJECT@, VRFW.chain.MENU) then
    return false
  end
  local n = VRFW.route_chains.of(n11)
  return n ~= nil and n.slot == slot
end

function VRFW.route_chains.reopen_step()
  local R = VRFW.route_chains.REOPEN
  if R == nil then
    return
  end
  if R.co ~= nil then
    local ok, err = coroutine.resume(R.co)
    if not ok then
      VRFW.route_chains.log("reopen error", err)
      VRFW.route_chains.REOPEN = nil
    elseif coroutine.status(R.co) == "dead" then
      VRFW.route_chains.REOPEN = nil
    end
    return
  end
  R.frames = R.frames + 1
  if R.frames > VRFW.route_chains.REOPEN_TIMEOUT then
    VRFW.route_chains.log("reopen dropped: the board never became idle on node slot", R.slot)
    VRFW.route_chains.REOPEN = nil
    return
  end
  R.idle = VRFW.route_chains.board_idle(R.slot) and R.idle + 1 or 0
  if R.idle >= VRFW.route_chains.REOPEN_SETTLE then
    local piece = n11
    VRFW.route_chains.log("reopen: node slot", R.slot, "piece", piece, "after", R.frames, "frames")
    R.co = coroutine.create(function()
      ScrollToPiece(piece)
      OpenCommandSelect(piece)
    end)
  end
end

-- Returns the rank of the "C" crest's badge (`rounding` as VRFW.match_rank.for_order).
function VRFW.route_chains.rank_of(sfi, rounding)
  if VRFW.chain ~= nil and sfi ~= nil then
    local n = VRFW.route_chains.load()[sfi]
    if n ~= nil and n.hub ~= nil then
      return VRFW.chain.hub_average(n.hub, rounding)
    elseif n ~= nil then
      return VRFW.chain.average(n.board, rounding)
    end
  end
  return nil
end
-- VRFW route_chains END
