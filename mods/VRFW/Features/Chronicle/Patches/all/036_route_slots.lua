-- lua_patch.scope: lazy
-- menu_engine: ROUTE SLOTS (VRFW base feature; docs/framework/route-board.md). Where a board piece save slot keeps its
-- clear and lock bits is the framework's script (Features/Chronicle/Scripts/chronicle.lua), the one implementation the scripts call too;
-- this part hands the game's own clear / lock / piece info calls of an extended slot or an own-clear difficulty to it.
if VRFW.route_slots == nil then
  local M = {
    PIECE = VRFW.commands.PIECE_INFO,        -- piece info (pieceIndex, field): field 6 = statusFlagIndex
    CLEAR_GET = VRFW.commands.GET_CHRONICLE_CLEAR_STATUS,   -- CMND_GET_CHRONICLE_CLEAR_STATUS (slot, difficulty)
    CLEAR_SET = VRFW.commands.SET_CHRONICLE_CLEAR_STATUS,   -- CMND_SET_CHRONICLE_CLEAR_STATUS (slot, on, difficulty)
    LOCK_GET = VRFW.commands.GET_CHRONICLE_LOCK_STATUS,    -- CMND_GET_CHRONICLE_LOCK_STATUS (slot, difficulty)
    LOCK_SET = VRFW.commands.SET_CHRONICLE_LOCK_STATUS,    -- CMND_SET_CHRONICLE_LOCK_STATUS (slot, locked, difficulty)
    STATUS = VRFW.commands.VRFW_CHRONICLE_STATUS,            -- (kind, slot, difficulty) -> the bit
    SET_STATUS = VRFW.commands.VRFW_CHRONICLE_SET_STATUS,    -- (kind, slot, on, difficulty) -> kept by the save service
    ROUTING = VRFW.commands.VRFW_CHRONICLE_ROUTING,          -- () -> first extended slot, own-clear difficulties
    EXTENDED = VRFW.commands.VRFW_CHRONICLE_EXTENDED_SLOTS,  -- () -> { piece index, slot, ... }
    BOARD = VRFW.commands.VRFW_CHRONICLE_BOARD,              -- () -> { slot, eventType, ... } per piece index
    base = nil,                -- first extended slot (per VM, from the script)
    own = nil,                 -- set of the own-clear difficulties (per VM, from the script)
    by_idx = nil,              -- piece index -> extended slot (per VM, built on first use)
    board = nil,               -- the loaded board pieces (per VM, read once the board is loaded)
    installed = false,
  }
  --- Advanced: Namespace of the route slot handling: route node clear and lock state per slot, and the piece clear marks of
  --- the own-clear difficulties (match-difficulties.md OwnClearBit) of every slot.
  VRFW.route_slots = M

  local function log(...)
    if PRINT ~= nil then
      pcall(PRINT, "VRFW.route_slots", ...)
    end
  end

  -- the script's routing: the first extended slot and the own-clear difficulties (nil until the script answers)
  local function routing()
    if M.base == nil then
      local ok, base, own = VRFW.host.try_command(M.ROUTING)
      if not ok or type(base) ~= "number" then
        return nil
      end
      local set = {}
      for d in string.gmatch(type(own) == "string" and own or "", "%d+") do
        set[tonumber(d)] = true
      end
      M.base, M.own = base, set
      log("routing: extended slots from", base, "own-clear difficulties", own)
    end
    return M.base, M.own
  end

  -- whether the script keeps the bit of `kind` of slot `slot` at difficulty `d` (else the game's flag block does)
  local function routed(kind, slot, d)
    local base, own = routing()
    return base ~= nil and type(slot) == "number" and ((kind == "clear" and own[d] == true) or slot >= base)
  end

  -- piece index -> extended slot of every route node with an extended slot (asked again while the board is not loaded)
  local function load()
    if M.by_idx ~= nil then
      return M.by_idx
    end
    local ok, flat = VRFW.host.try_command(M.EXTENDED)
    if not ok or type(flat) ~= "table" then
      if not M.extended_unanswered then
        --- Internal: true once this VM logged that the script gave no extended slots (the board's pieces not loaded).
        M.extended_unanswered = true
        VRFW.logger.new("VRFW.route_slots")("no extended slots yet (", ok, tostring(flat),
          "): an extended node's piece info answers its proxy slot until the board's pieces are loaded")
      end
      return {}
    end
    local by_idx = {}
    for i = 1, #flat - 1, 2 do
      by_idx[flat[i]] = flat[i + 1]
    end
    --- Internal: map from piece index to its extended slot, read once the board is loaded.
    M.by_idx = by_idx
    log("extended slots", #flat / 2)
    return by_idx
  end

  --- Advanced: The board pieces the game loaded, read once per VM with one script call (CMND_VRFW_CHRONICLE_BOARD):
  --- `{count = n, slot = {[piece index] = save slot}, event = {[piece index] = eventType}}`, piece indices 0..n-1. The
  --- slot is the one `funcLuaCommand(PIECE_INFO, index, 6)` answers (an extended node's own slot), so a board loop reads
  --- it here instead of a piece info call per piece. Empty (count 0) while the board's pieces are not loaded (asked again).
  function M.board_pieces()
    if M.board ~= nil then
      return M.board
    end
    local ok, flat = VRFW.host.try_command(M.BOARD)
    local out = {count = 0, slot = {}, event = {}}
    if not ok or type(flat) ~= "table" then
      return out
    end
    for i = 1, #flat - 1, 2 do
      local idx = out.count
      out.slot[idx], out.event[idx] = flat[i], flat[i + 1]
      out.count = idx + 1
    end
    if out.count > 0 then
      --- Internal: the loaded board pieces of this VM (static while the board is open).
      M.board = out
      log("board pieces", out.count)
    end
    return out
  end

  --- Advanced: Reads a route-slot flag of kind `kind` ("clear" / "lock") of slot `slot` at difficulty `d`, wherever it
  --- lives (the script's answer).
  function M.get(kind, slot, d)
    return VRFW.host.command(M.STATUS, kind, slot, d) == true
  end

  --- Internal: Writes a route-slot flag of kind `kind`; true when the save service keeps it (else the game's flag block).
  function M.set(kind, slot, on, d)
    return VRFW.host.command(M.SET_STATUS, kind, slot, on, d) == true
  end

  --- Advanced: Whether board piece save slot `slot` is cleared on difficulty `d`, wherever its mark lives (own-clear
  --- record, extended slot or the retail byte); every reader outside the board menus asks here.
  function M.cleared(slot, d)
    if type(slot) ~= "number" or type(d) ~= "number" then
      return false
    end
    return M.get("clear", slot, d)
  end

  -- the route slot answers of the game's piece info, clear and lock calls; the argument count is passed on unchanged
  -- (a C command may check it)
  local function handler(nxt, ...)
    local cmd, a, b, c = ...
    if cmd == M.PIECE and b == 6 and type(a) == "number" then
      local slot = load()[a]
      if slot ~= nil then
        return true, slot
      end
    elseif cmd == M.CLEAR_GET and routed("clear", a, b) then
      return M.get("clear", a, b)
    elseif cmd == M.LOCK_GET and routed("lock", a, b) then
      return M.get("lock", a, b)
    elseif cmd == M.CLEAR_SET and routed("clear", a, c) then
      M.set("clear", a, b, c)
      return
    elseif cmd == M.LOCK_SET and routed("lock", a, c) then
      M.set("lock", a, b, c)
      return
    end
    return nxt(...)
  end

  --- Advanced: Registers the route-slot command hook once per VM (the menus call it at OnInit); answers true, or false,
  --- why. The command hooks keep it on the command function of every script object loaded later in the VM
  --- (VRFW.host.rehook_commands).
  function M.install()
    if M.installed then
      return false, "already installed"
    end
    if type(funcLuaCommand) ~= "function" then
      VRFW.logger.new("VRFW.route_slots").warn("piece info hook not installed: no command function yet")
      return false, "no command function yet"
    end
    --- Internal: true once the route slot command hook is registered in this VM.
    M.installed = VRFW.host.hook_command({ M.PIECE, M.CLEAR_GET, M.LOCK_GET, M.CLEAR_SET, M.LOCK_SET }, handler,
      "VRFW.route_slots")
    if not M.installed then
      VRFW.logger.new("VRFW.route_slots").warn("piece info hook not installed: the command function could not be hooked")
      return false, "the command function could not be hooked"
    end
    return true
  end
end
