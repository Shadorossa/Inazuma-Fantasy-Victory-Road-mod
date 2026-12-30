-- The player bank with the players the save does not have, faded after the owned ones (docs/mods/basicqol.md, B5b): the
-- plain bank while the option row BasicQOL.bank_missing is on, and the bank the team planner opens to plan a slot
-- (Features/TeamPlanner/Patches/chara_bank_menu/480_team_planner.lua). The list itself is Scripts/missing_players.lua.
-- In the plain bank Accept on one of them opens «How to get it»; nothing of the game ever works on his empty handle.
-- Event-driven: each build of the list, each card drawn and each key; nothing per frame.
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if VRFW.host ~= nil and BasicQOL.team_planner ~= nil and BasicQOL.missing_players == nil then
  local TP = BasicQOL.team_planner
  local C = VRFW.commands
  local Crc = VRFW.crc32
  local K = {
    ID = "BasicQOL.missing_players.",
    STEM = "chara_bank_menu",
    OPTION = "BasicQOL.bank_missing",
    LIST = Crc("team14_01_chara_bank_list"),
    CARD = Crc("team00_01_chara_card_for_list"),
    CHECK_MARK = Crc("team00_01_p4_check_mark"),
    HIDDEN_MESHES = { TP.MESH_LOCK_BIG, TP.MESH_LOCK_SMALL, TP.MESH_BOOKING_BIG, TP.MESH_BOOKING_SMALL },
    -- The bank's own script locals (VRFW.host.local_value).
    MODE = "n18",                -- what the bank is doing: one of the modes below, 0 = plain
    CLUB_ROOM = "flag2",         -- the bank of the bonds town's club room
    PLATE_OPEN = "flag",         -- the player's page is open
    SEARCH = "s",                -- the name searched
    MODE_PICK = 3,               -- a team's place takes a card of the list
    MODE_RELEASE = 5,            -- quick release
    -- OnFunction's keys that ask for the focused player.
    KEY_PAGE = 3173625008,       -- opens and closes his page
    KEY_PAGE_TURN = 3959000859,  -- the other pages while it is open (closed: from the list to the team)
    KEY_SKILLS = 3108586762,     -- his techniques in detail
    -- The counter's two forms: one number, or «n / m» (the game's own for a filtered list).
    NODE_VISIBLE = 2158717427,   -- (layer, node, on, instance)
    ONE_NODE = Crc("_pos_num_bank01_off"),
    ONE = Crc("num_bank_count01"),
    TWO_NODE = Crc("_pos_num_bank01_on"),
    TWO_FIRST = 2872982514,
    TWO_LAST = 119370028,
  }
  -- planning: the bank plans a slot (every card's A is the planner's); owned_only: who opened the bank wants an owned
  -- card; on, search: what the script side was last told; again: the owned players changed since it read them;
  -- counts: { owned, missing } of the list; faded: [card instance] = true
  local M = { planning = false, owned_only = false, usable = false, on = false, search = "", again = true, counts = nil, faded = {} }
  --- The players the save does not have in the player bank (docs/mods/basicqol.md, B5b).
  BasicQOL.missing_players = M
  --- Set by the team planner: answers true when this bank was opened to plan a slot. Asked once, as the bank opens.
  M.opened_to_plan = nil

  local function bank_local(name)
    return VRFW.host.local_value(K.STEM, name)
  end

  local function mode()
    return bank_local(K.MODE) or 0
  end

  -- The filtered grid of one player's sets (VRFW.bank_set_grid) is up.
  local function set_grid()
    return VRFW.bank_set_grid ~= nil and VRFW.bank_set_grid.on ~= nil
  end

  -- Whether the next list holds the missing players, and the name it is searched by ("" = no search). Not where the bank
  -- must give an owned card (a team's place that takes one, quick release, the club room, «Add from the bank»), nor in
  -- «Recent», the release tab, the set grid and a search with no name yet.
  local function wanted()
    if not M.usable or M.owned_only then return false, "" end
    if not M.planning and VRFW.host.command(C.VRFW_OPTION_GET, K.OPTION) ~= 1 then return false, "" end
    local now = mode()
    if now == K.MODE_PICK or now == K.MODE_RELEASE or bank_local(K.CLUB_ROOM) == true then return false, "" end
    if TP.ask("IsSwapHistoryEnabled") or TP.ask("IsRemoveCharaOnlyEnabled") then return false, "" end
    if set_grid() and VRFW.bank_set_grid.own_build then return false, "" end
    if TP.ask("IsNameSearchEnabled") then
      local name = bank_local(K.SEARCH)
      if type(name) ~= "string" or name == "" then return false, "" end
      return true, name
    end
    return true, ""
  end

  -- Tells the script side what the list being built holds, when that changed.
  local function tell()
    local on, search = wanted()
    if on == M.on and search == M.search and not (on and M.again) then return end
    local known = VRFW.host.command(C.BASICQOL_BANK_MISSING, on, search, on and M.again)
    M.on, M.search = on and type(known) == "number", search
    if on then M.again = false end
  end

  -- Builds the list again, the cursor where it was when that row still stands.
  local function rebuild()
    local row = VRFW.host.menu_command(C.FOCUSED_ROW, K.LIST)
    ApplyCharaBankFilter()
    local count = TP.ask("GetCharaCountInList") or 0
    if type(row) == "number" and row > 0 and row < count then VRFW.host.menu_command(C.LIST_FOCUS_ROW, K.LIST, row) end
  end

  -- The card param of list row `row` when he is missing, else 0.
  local function missing_at(row)
    if not M.on or type(row) ~= "number" then return 0 end
    local param = VRFW.host.command(C.BASICQOL_BANK_MISSING_ROW, row)
    return type(param) == "number" and param or 0
  end

  --- The card param of the list's focused card when he is a missing player, else 0. Call: in a handler.
  function M.focused()
    return missing_at(M.on and VRFW.host.menu_command(C.FOCUSED_ROW, K.LIST) or nil)
  end

  -- Draws the card of missing player `param` on (layer, inst), faded.
  local function draw(layer, inst, param)
    local usable, alpha, rarity = TP.info()
    if not usable then return end
    local kind = { big = false, leader = false, pos = TP.best_position(param), main = true, manager = false }
    VRFW.host.menu_command(C.SET_LAYER_VISIBLE, layer, inst, TP.fill(layer, inst, param, kind, rarity))
    VRFW.host.menu_command(C.SET_LAYER_VISIBLE, K.CHECK_MARK, inst, false)
    for _, mesh in ipairs(K.HIDDEN_MESHES) do VRFW.host.menu_command(C.SET_MESH_VISIBLE, layer, mesh, false, inst) end
    TP.alpha(layer, inst, alpha)
    M.faded[inst] = true
  end

  local function on(point, phase, fn, create)
    VRFW.host.on(K.STEM, point, { id = K.ID .. point, phase = phase, create = create, fn = fn })
  end

  on("OnInit", "before", function()
    M.planning, M.on, M.search, M.again, M.counts, M.faded = false, false, "", true, nil, {}
    M.owned_only = VRFW.param.take(TP.KEY_OWNED_ONLY) ~= nil
    -- the story lists only its own players: there nobody else is missing
    M.usable = TP.info() == true and not VRFW.mode.is("story")
    M.planning = M.usable and M.opened_to_plan ~= nil and M.opened_to_plan() == true
  end)

  on("FinalizeMenu", "before", function()
    M.on = false
    VRFW.host.command(C.BASICQOL_BANK_MISSING, false, "", true)
  end, true)

  on("SetCharaBankListFilter", "before", tell)

  -- A place of a team that takes a card of the list shows the list as it is (the game builds none), and so does the way
  -- back: the list is built again there. The other modes build their own.
  on("ChangeSelectMode", "around", function(nxt, ...)
    local before = mode()
    local r = table.pack(nxt(...))
    local now = mode()
    if before == K.MODE_RELEASE and now ~= before then M.again = true end
    if (before == K.MODE_PICK) ~= (now == K.MODE_PICK) and not set_grid() and wanted() ~= M.on then rebuild() end
    return table.unpack(r, 1, r.n)
  end)

  -- A released player is missing from now on.
  on("RemoveCharaFromCharaBank", "before", function() M.again = true end)

  -- A missing player's row gets the game's row without its card, then his faded card. Only a card drawn now is asked for:
  -- the game calls this for every row on every frame.
  on("UpdateItem", "around", function(nxt, layer, inst, row, handle, focused, card, ...)
    if not card or (not M.on and not M.faded[inst]) then return nxt(layer, inst, row, handle, focused, card, ...) end
    local param = handle == 0 and missing_at(row) or 0
    if param == 0 then
      local r = table.pack(nxt(layer, inst, row, handle, focused, card, ...))
      if M.faded[inst] then
        M.faded[inst] = nil
        TP.alpha(layer, inst, 1)
      end
      return table.unpack(r, 1, r.n)
    end
    local r = table.pack(nxt(layer, inst, row, handle, focused, false, ...))
    draw(layer, inst, param)
    return table.unpack(r, 1, r.n)
  end)

  -- The counter: owned / all of the tab, in the game's form for a filtered list. The set grid keeps the numbers of the
  -- list it was opened from.
  on("UpdateCharaCountInList", "after", function()
    if not set_grid() then M.counts = M.on and { VRFW.host.command(C.BASICQOL_BANK_MISSING_COUNTS) } or nil end
    local owned, missing = table.unpack(M.counts or {})
    if type(missing) ~= "number" or missing <= 0 then return end
    -- The nodes go first: showing a node shows every mesh under it, the numbers' white place marks too, and a number
    -- shown after it hides its own mark.
    VRFW.host.menu_command(K.NODE_VISIBLE, K.LIST, K.TWO_NODE, true, 0)
    VRFW.host.menu_command(K.NODE_VISIBLE, K.LIST, K.ONE_NODE, false, 0)
    for id, value in pairs({ [K.TWO_FIRST] = owned, [K.TWO_LAST] = owned + missing }) do
      VRFW.host.menu_command(C.PRIM_VALUE, K.LIST, 0, VRFW.host.menu_command(C.PRIM_INDEX, K.LIST, 0, id), value)
      VRFW.host.menu_command(C.PRIM_VISIBLE, K.LIST, 0, id, true)
    end
    VRFW.host.menu_command(C.PRIM_VISIBLE, K.LIST, 0, K.ONE, false)
  end)

  -- Accept on a missing player of the plain bank: how to get him.
  on("OnEnter", "around", function(nxt, layer, ...)
    local param = (layer == K.LIST and not M.planning and mode() == 0) and M.focused() or 0
    if param == 0 then return nxt(layer, ...) end
    local shown = VRFW.how_to_get.start(param, { player = true, menu = Crc(K.STEM), back = function()
      M.again = true
      rebuild()
    end })
    if not shown then TP.snd(TP.SY_ERROR) end
    return 1
  end)

  -- The keys that ask for the focused player say no on a missing one, where the game would keep silent. Closing his empty
  -- page and leaving the list for the team stay the game's.
  on("OnFunction", "around", function(nxt, key, ...)
    local plate = bank_local(K.PLATE_OPEN) == true
    local asks = key == K.KEY_SKILLS or (key == K.KEY_PAGE and not plate) or (key == K.KEY_PAGE_TURN and plate)
    if asks and M.on and mode() == 0 and VRFW.host.menu_command(C.IS_CTRL_FOCUS_ACTIVE, K.CARD) == true and M.focused() ~= 0 then
      TP.snd(TP.SY_ERROR)
      return
    end
    return nxt(key, ...)
  end)
end
