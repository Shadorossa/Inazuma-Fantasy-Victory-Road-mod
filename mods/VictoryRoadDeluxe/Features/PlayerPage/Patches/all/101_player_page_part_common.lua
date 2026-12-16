-- lua_patch.scope: lazy

-- The player page's common part: its constants, keys and events.
-- A lazy library: the player page block (Graft/victoryroaddeluxe_player_page/player_page.lua) calls the installer
-- where the piece ran before, so a menu loads only the pieces its block installs. No engine call at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
function VictoryRoadDeluxe.player_page_part_common()
-- No engine call while the chunk loads.
-- The page's loader.log lines (VRFW.logger).
local CommonLog = VRFW.logger.new("VictoryRoadDeluxe")
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VictoryRoadDeluxe.PLATE_PAGES == nil then
  VictoryRoadDeluxe.PLATE_PAGES = true            -- false: no PERFIL / ATRIBUTOS pages (ATRIBUTOS = radar + moves)
end
VictoryRoadDeluxe.PLAYER_PAGE_DESCRIPTION, VictoryRoadDeluxe.PLAYER_PAGE_STATS = 6, 7                  -- page indices
VictoryRoadDeluxe.PLAYER_PAGE_DESCRIPTION_TYPE, VictoryRoadDeluxe.PLAYER_PAGE_STATS_TYPE = 8, 9        -- personal-plate page types (retail 0-4, the Spirit page 5, career 6)
if VictoryRoadDeluxe.PLATE_PAGES and VRFW.player_pages ~= nil and (VictoryRoadDeluxe.PLAYER_PAGE_HOST == nil or VictoryRoadDeluxe.PLAYER_PAGE_HOST.pages ~= false) then
  -- This block draws the page dots on the status base object the mod swaps in.
  VRFW.player_pages.set_dots_owner("VictoryRoadDeluxe")
  VRFW.player_pages.add({name = "VictoryRoadDeluxe.Profile", index = VictoryRoadDeluxe.PLAYER_PAGE_DESCRIPTION, type = VictoryRoadDeluxe.PLAYER_PAGE_DESCRIPTION_TYPE, first = true})
  VRFW.player_pages.add({name = "VictoryRoadDeluxe.Stats", index = VictoryRoadDeluxe.PLAYER_PAGE_STATS, type = VictoryRoadDeluxe.PLAYER_PAGE_STATS_TYPE,
    after = "VictoryRoadDeluxe.Profile"})
end
-- The plate opens on PERFIL.
if VictoryRoadDeluxe.PLATE_PAGES and VictoryRoadDeluxe.PLAYER_PAGE_START ~= false and not VictoryRoadDeluxe.PLAYER_PAGE_STARTED
    and (VictoryRoadDeluxe.PLAYER_PAGE_HOST == nil or VictoryRoadDeluxe.PLAYER_PAGE_HOST.pages ~= false) and type(GetNowPageIdx) == "function"
    and type(SetNowPageIdx) == "function" then
  local ok, cur = pcall(GetNowPageIdx)
  if ok and cur == 0 then
    pcall(SetNowPageIdx, VictoryRoadDeluxe.PLAYER_PAGE_DESCRIPTION)
  end
  VictoryRoadDeluxe.PLAYER_PAGE_STARTED = true
end


-- The menu event the plate's pointer sends with (target page, direction, the crc of the menu that steps).
VictoryRoadDeluxe.POINTER_PAGE_EVENT = "VictoryRoadDeluxe.PointerPage"
-- The plate's keys: the plate is not the menu that takes the input, the screen that shows it is. That screen's input rows
-- turn R3 into its retail function 3108586762 (CMD_FUNC6 -> CMD_FUNCTION, the move detail key of soccer_formation_menu
-- and the character banks) and L3 into victoryroaddeluxe_plate_l3 (CMD_FUNC5, the row Features/PlayerPage/Menus/plate_keys.toml
-- adds); pointer_listen.lua relays both to the plate's script as the menu event PLATE_KEY_EVENT (payload: the function
-- id), and a plate piece that acts on the key answers in the menu param PLATE_KEY_TAKEN.
VictoryRoadDeluxe.PLATE_KEY_R3 = 3108586762
VictoryRoadDeluxe.PLATE_KEY_L3 = VRFW.name_ids.victoryroaddeluxe_plate_l3
VictoryRoadDeluxe.PLATE_KEYS = {[VictoryRoadDeluxe.PLATE_KEY_R3] = true, [VictoryRoadDeluxe.PLATE_KEY_L3] = true}
VictoryRoadDeluxe.PLATE_KEY_EVENT = "VictoryRoadDeluxe.PlateKey"
VictoryRoadDeluxe.PLATE_KEY_TAKEN = "VictoryRoadDeluxe.plate_key_taken"
VictoryRoadDeluxe.PLATE_KEY_MENU = "personal_plate_menu"   -- the script that receives the keys
-- The screen tells the plate's script whether it shows a player on the plate (payload: true) or hid the plate for an
-- empty cell (false): plate_subject.lua sends it, 101_player_page_part_empty_equipment.lua G.host_subject hears it.
VictoryRoadDeluxe.PLATE_SUBJECT_EVENT = "VictoryRoadDeluxe.plate_subject"

--- The screen side: true when a plate piece took the press of key `key` (a PLATE_KEYS function id); the screen then
--- skips its own handling of it.
function VictoryRoadDeluxe.plate_key(key)
  VRFW.param.clear(VictoryRoadDeluxe.PLATE_KEY_TAKEN)
  if VRFW.menu_event.emit(VictoryRoadDeluxe.PLATE_KEY_EVENT, key) == 0 then
    return false
  end
  return VRFW.param.take(VictoryRoadDeluxe.PLATE_KEY_TAKEN) ~= nil
end

--- The plate side (OnInit or later): `fn()` runs on each relayed press of key `key`; when it answers true the press is
--- taken. `owner` names the piece (one subscription per owner).
function VictoryRoadDeluxe.on_plate_key(owner, key, fn)
  return VRFW.menu_event.on(VictoryRoadDeluxe.PLATE_KEY_EVENT, VRFW.crc32(VictoryRoadDeluxe.PLATE_KEY_MENU), owner,
    function(pressed)
      if pressed == key and fn() == true then
        VRFW.param.replace(VictoryRoadDeluxe.PLATE_KEY_TAKEN, 1)
        local page = VictoryRoadDeluxe.player_page
        if type(page) == "table" and type(page.layout_due) == "function" then
          page.layout_due()                    -- the key changed what the plate shows
        end
      end
    end)
end

-- The OnFunction id of the character banks' page keys (L2 / R2; its name is not known).
VictoryRoadDeluxe.BANK_PAGE_FUNCTION = 3959000859

-- A click on a page dot or the Q / E glyph asks the menu that owns the page index to step through its own Q/E path.
function VictoryRoadDeluxe.player_page_pointer_page(target, dir, bank)
  local P = VRFW.player_pages
  if type(target) == "number" and P ~= nil then
    P.go_to(target)
  end
  local right = type(dir) == "number" and dir > 0
  local ok, err = true, nil
  if type(OnFunction) == "function" then
    if bank == true then
      ok, err = pcall(OnFunction, VictoryRoadDeluxe.BANK_PAGE_FUNCTION, right and VRFW.name_ids.next or VRFW.name_ids.prev)
    else
      ok, err = pcall(OnFunction, right and VRFW.name_ids.right or VRFW.name_ids.left)
    end
  end
  if P ~= nil then
    P.go_to(nil)
  end
  if not ok then
    CommonLog("PlayerPage pointer page error", tostring(err))
  end
  return ok
end

VictoryRoadDeluxe.PLAYER_PAGE_FANTASY_MOVES = VictoryRoadDeluxe.PLAYER_PAGE_FANTASY_MOVES or {}
do
  local F = VictoryRoadDeluxe.PLAYER_PAGE_FANTASY_MOVES
  F.GET_SKILL = VRFW.commands.CHARA_EQUIPPED_SKILL               -- (charaStHdl, list position 0..5) -> move (save skill_list)
  F.LEARNABLE = VRFW.commands.LEARNABLE_SKILLS              -- (charaStHdl) -> ok, {move per slot}, {unlock level per slot}
  F.SKILL_INFO = VRFW.commands.GET_SOCCER_SKILL_INFO             -- (move, 9) -> ok, category (8 = an aura)
  F.ROW_COUNT = 6
  F.SKILL_SET = VRFW.commands.VRFW_SKILL_SET
  F.BOARD_ROWS = VRFW.commands.VICTORYROADDELUXE_BOARD_ROWS     -- (charaStHdl) -> true, {move, set move, opening level} per slot 1..6
  F.BOARD_ROW_VALUES = 3                -- the values the board answers per slot
  F.FULL_SET = VRFW.commands.VICTORYROADDELUXE_BOARD_FULL_SET   -- (card, owner handle | 0) -> true, {set move, learn level, learned} per slot 1..6
  F.FULL_SET_VALUES = 3                 -- the values the full set answers per slot
  F.SET_OWNER = VRFW.crc32("VRFW.plate_set_owner")   -- param: the plate shows the card's whole set, learned by this saved copy (0 = none)
  F.STATUS_CARD = 4                     -- CHARA_STATUS field: the player's card
  F.STATUS_LEVEL = 0                    -- CHARA_STATUS field: the level the plate draws for the player
  F.STATUS_LOCK_GATE = 37               -- CHARA_STATUS field the retail fill reads before a padlock: not 0 draws the row blank

  local function IsAura(call, move)
    if move == 0 then
      return false
    end
    local ok, known, category = pcall(call, F.SKILL_INFO, move, 9)
    return ok and known and category == 8
  end

  -- Returns the 6 rows of the framework's effective skill set (CMND_VRFW_SKILL_SET).
  local function ServiceRows(call, hdl, list)
    local r = {pcall(call, F.SKILL_SET, hdl)}
    if r[1] ~= true or r[2] ~= true then
      return nil
    end
    -- r[1] pcall ok, r[2] answered, r[3..6] aura, mix, aura_from, mix_from, r[7..12] rows, r[13..18] techniques
    local rows = {}
    for i = 1, F.ROW_COUNT do
      local p = tonumber(r[6 + i]) or -1
      local id = VRFW.ids.unsigned(r[12 + i])
      local slot = p >= 0 and p or nil
      if id ~= 0 then
        rows[i] = {move = id, position = (slot ~= nil and list[slot] == id) and slot or nil, slot = slot}
      else
        rows[i] = {move = 0, slot = slot}
      end
    end
    return rows
  end

  VRFW.host.wrap("SetPersonalPlateType", function(orig)
    return function(kind, ...)
      F.plateType = kind
      return orig(kind, ...)
    end
  end)

  F.CARD_OF_SOCCER_CHARA = 24           -- GetSoccerCharaInfo(soccer handle, 24) -> ok, the player's card

  -- Returns the card whose moves a plate row shows.
  function F.card(hdl)
    if F.plateType ~= 1 then
      return hdl
    end
    if type(GetSoccerCharaInfo) ~= "function" then
      return nil
    end
    local ok, found, card = pcall(GetSoccerCharaInfo, hdl, F.CARD_OF_SOCCER_CHARA)
    if ok and found ~= false and type(card) == "number" and card ~= 0 then
      return card
    end
    return nil
  end

  local function MatchMemberRows(hdl, list)
    local page = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe.page or nil
    if F.plateType ~= 1 or type(page) ~= "table" or type(page.match_member_set) ~= "function" then
      return nil
    end
    local ok, member = pcall(page.match_member_set, hdl)
    if not ok or type(member) ~= "table" or type(member.techniques) ~= "table" then
      return nil
    end
    local rows = {}
    for i = 1, F.ROW_COUNT do
      local id = VRFW.ids.unsigned(member.techniques[i])
      local slot = member.rows ~= nil and member.rows[i] or nil
      if id ~= 0 then
        rows[i] = {move = id, position = (slot ~= nil and list[slot] == id) and slot or nil, slot = slot}
      else
        rows[i] = {move = 0}
      end
    end
    return rows
  end

  -- Returns the list position (0..5) that holds `move` in `list`, or nil.
  local function ListPosition(list, move)
    if move == 0 then
      return nil
    end
    for p = 0, F.ROW_COUNT - 1 do
      if list[p] == move then
        return p
      end
    end
    return nil
  end

  -- Returns the level the plate draws card `hdl` at (a screen may draw him at another level than his own), or nil.
  local function ShownLevel(call, hdl)
    local ok, level = pcall(call, VRFW.commands.CHARA_STATUS, hdl, F.STATUS_LEVEL)
    return ok and tonumber(level) or nil
  end

  -- Returns the 6 rows of the skill board for card `hdl`, a slot still closed at the shown level carrying its set move and opening level as `lock`; nil in a match or when the board does not answer.
  local function BoardRows(call, hdl, list)
    if F.plateType == 1 then
      return nil
    end
    local r = table.pack(VRFW.host.command(F.BOARD_ROWS, hdl))
    if r[1] ~= true then
      return nil
    end
    local level = ShownLevel(call, hdl)
    local rows = {}
    for i = 1, F.ROW_COUNT do
      local at = 1 + (i - 1) * F.BOARD_ROW_VALUES
      local move = VRFW.ids.unsigned(r[at + 1])
      local set = VRFW.ids.unsigned(r[at + 2])
      local opens = tonumber(r[at + 3]) or 0
      local position = ListPosition(list, move)
      if level ~= nil and opens > level then
        rows[i] = {move = 0, slot = i - 1, lock = {level = opens, move = set}}
      else
        rows[i] = {move = move, position = position, slot = position or (i - 1)}
      end
    end
    return rows
  end

  -- The full-set answers of this view screen by "card:owner", asked once instead of once per plate row.
  F.full_sets = {}
  local function FullSet(card, owner)
    local key = card .. ":" .. owner
    local r = F.full_sets[key]
    if r == nil then
      r = table.pack(VRFW.host.command(F.FULL_SET, card, owner))
      if r[1] ~= true then
        return r
      end
      F.full_sets[key] = r
    end
    return r
  end

  -- Returns the 6 rows of the whole set of card `hdl` on a view screen that asks for it (VRFW.plate_set_owner): a set
  -- move the owner has learned as a normal row, every other set move under its padlock with the level he learns it at;
  -- nil in a match, without the param or when the board does not answer.
  local function SetRows(call, hdl, list)
    if F.plateType == 1 then
      return nil
    end
    if not VRFW.param.has(F.SET_OWNER) then
      if next(F.full_sets) ~= nil then
        F.full_sets = {}
      end
      return nil
    end
    local okc, card = pcall(call, VRFW.commands.CHARA_STATUS, hdl, F.STATUS_CARD)
    if not okc or type(card) ~= "number" or card == 0 then
      return nil
    end
    local owner = VRFW.ids.unsigned(VRFW.param.get(F.SET_OWNER) or 0)
    local r = FullSet(card, owner)
    if r[1] ~= true then
      return nil
    end
    local rows = {}
    for i = 1, F.ROW_COUNT do
      local at = 1 + (i - 1) * F.FULL_SET_VALUES
      local move = VRFW.ids.unsigned(r[at + 1])
      local need = tonumber(r[at + 2]) or 0
      if move == 0 then
        rows[i] = {move = 0, slot = i - 1, set = true}
      elseif r[at + 3] == true then
        local position = ListPosition(list, move)
        rows[i] = {move = move, position = position, slot = position or (i - 1), set = true}
      else
        rows[i] = {move = 0, slot = i - 1, set = true, lock = {level = math.max(1, need), move = move}}
      end
    end
    return rows
  end

  -- Whether `row` is drawn as a closed slot of the skill board (never in a match: the match plays the set as it is).
  function F.row_locked(row)
    return F.plateType ~= 1 and type(row) == "table" and row.lock ~= nil
  end

  -- Returns the 6 rows of card `hdl`.
  function F.rows(call, hdl)
    local list = {}
    for p = 0, F.ROW_COUNT - 1 do
      list[p] = VRFW.ids.unsigned(call(F.GET_SKILL, hdl, p))
    end
    local member = MatchMemberRows(hdl, list)
    if member ~= nil then
      return member
    end
    local set = SetRows(call, hdl, list)
    if set ~= nil then
      return set
    end
    local board = BoardRows(call, hdl, list)
    if board ~= nil then
      return board
    end
    local served = ServiceRows(call, hdl, list)
    if served ~= nil then
      return served
    end
    local rows = {}
    for r = 1, F.ROW_COUNT do
      local p = r - 1
      local id = list[p] or 0
      if id ~= 0 then
        rows[r] = IsAura(call, id) and {move = 0, slot = p} or {move = id, position = p, slot = p}
      else
        rows[r] = {move = 0, slot = p}
      end
    end
    return rows
  end

  -- A row being filled answers the move grade of its projected list position (nil: the retail answer).
  F.grade_row = nil
  VRFW.host.wrap("GetSkillEvoLevelByCharaStHdl", function(grade)
    return function(h, p, ...)
      local row = F.grade_row
      if row ~= nil and h == row.card and p == row.slot then
        if row.position == nil then
          return 0
        end
        return grade(h, row.position, ...)
      end
      return grade(h, p, ...)
    end
  end, {id = "VictoryRoadDeluxe.player_page_grade"})

  -- A fill pass: one or more row fills run together (a single row fill, or the six of UpdateFormationCharaSkill). Inside
  -- it the six rows of a card are worked out once (F.pass_rows) and the parameters the rows and the plate member read are
  -- asked once (VRFW.param.held). Until 2026-12-03 every row fill worked out all six rows again, each with six move reads
  -- and the plate member's parameter reads behind every one (owner log 2026-12-03 09:43, Player Bank: 896 parameter
  -- reads in one frame from 122_plate_member). A swap (CMND_SET_SKILL) inside a pass drops the kept rows.
  F.pass = nil
  function F.in_pass(fn, ...)
    if F.pass ~= nil then
      return fn(...)
    end
    F.pass = {rows = {}}
    local r = table.pack(pcall(VRFW.param.held, fn, ...))
    F.pass = nil
    if not r[1] then
      error(r[2], 0)
    end
    return table.unpack(r, 2, r.n)
  end
  -- The six rows of card `card`: kept for the running fill pass (a row source answering for one focused row, F.raw_call,
  -- is never kept).
  function F.pass_rows(call, card)
    local pass = F.pass
    if pass == nil or F.raw_call ~= nil then
      return F.rows(F.raw_call or call, card)
    end
    local rows = pass.rows[card]
    if rows == nil then
      rows = F.rows(call, card)
      pass.rows[card] = rows
    end
    return rows
  end
  -- A move written into a card's list: the rows kept by the running pass are worked out again.
  function F.rows_changed()
    if F.pass ~= nil then
      F.pass.rows = {}
    end
  end

  local function FillRow(orig, hdl, slot, ...)
    local call = funcLuaCommand
    local card = F.card(hdl)
    if card == nil then
      F.shown[slot] = nil
      return orig(hdl, slot, ...)
    end
    local okRows, rows = pcall(F.pass_rows, call, card)
    if not okRows or type(rows) ~= "table" then
      if not F.rows_failed then
        F.rows_failed = true
        CommonLog("PlayerPage fantasy moves: no rows, left empty", tostring(rows))
      end
      rows = {}
    end
    local row = rows[slot + 1] or {move = 0}
    if VRFW.plate_redraw ~= nil then
      VRFW.plate_redraw.note("move row")     -- the redraw's log line tells whether the page change filled the rows
    end
    local move = row.move
    local need = 0
    if F.row_locked(row) and row.lock.move ~= 0 and not IsAura(call, row.lock.move) then
      move, need = row.lock.move, row.lock.level
    end
    F.shown[slot] = {hdl = card, move = move, slot = row.slot or slot}
    local learnable = nil
    if need > 0 then
      local moves, levels = {}, {}
      for i = 1, F.ROW_COUNT do
        moves[i] = 0
        levels[i] = 0
      end
      moves[slot + 1] = move
      levels[slot + 1] = need
      learnable = {moves, levels}
    end
    -- The retail fill reads this row's move and its learn level from the projected list.
    local status = VRFW.commands.CHARA_STATUS
    local learn_level = VRFW.commands.VRFW_CHARACTER_LEARN_LEVEL
    local function answer(nxt, cmd, a, b, ...)
      if a == card then
        -- A row of the whole set answers its own learn level, 0 for a move the owner has learned.
        if cmd == learn_level and row.set == true and move ~= 0 and VRFW.ids.unsigned(b) == move then
          local _, level = nxt(cmd, a, b, ...)
          return need, level
        end
        if cmd == F.GET_SKILL and b == slot then
          return need > 0 and 0 or move
        end
        if cmd == F.LEARNABLE then
          if learnable ~= nil then
            return true, learnable[1], learnable[2]
          end
          return false
        end
        -- A closed slot keeps its padlock on every character, staff included.
        if cmd == status and b == F.STATUS_LOCK_GATE and need > 0 then
          return 0
        end
        -- A move not learned yet keeps its padlock on a player drawn at or past its level (a view screen's level cap).
        if cmd == status and b == F.STATUS_LEVEL and need > 0 then
          local level = nxt(cmd, a, b, ...)
          if type(level) == "number" and level >= need then
            return need - 1
          end
          return level
        end
      end
      return nxt(cmd, a, b, ...)
    end
    F.grade_row = {card = card, slot = slot, position = row.position}
    local answered = {[F.GET_SKILL] = answer, [F.LEARNABLE] = answer}
    if status ~= nil then
      answered[status] = answer
    end
    if learn_level ~= nil and row.set == true then
      answered[learn_level] = answer
    end
    local ok, r1, r2, r3 = pcall(VRFW.host.with_commands, answered, orig, hdl, slot, ...)
    F.grade_row = nil
    if not ok then
      CommonLog("PlayerPage fantasy moves: row fill failed, left empty", tostring(r1))
      return 0
    end
    return r1, r2, r3
  end

  VRFW.host.wrap("SetupPersonalPlateCharaSkillItem", function(orig)
    return function(hdl, slot, ...)
      if type(hdl) ~= "number" or hdl == 0 or type(slot) ~= "number" or slot < 0 or slot >= F.ROW_COUNT
          or type(funcLuaCommand) ~= "function" then
        return orig(hdl, slot, ...)
      end
      return F.in_pass(FillRow, orig, hdl, slot, ...)
    end
  end)
  -- The six row fills of a player or page change share one pass (a menu without this function is left alone).
  VRFW.host.wrap("UpdateFormationCharaSkill", function(orig)
    return function(...)
      return F.in_pass(orig, ...)
    end
  end, {id = "VictoryRoadDeluxe.player_page_fill_pass"})

  -- The retail focus of a move row reads the move of the focused instance from the list.
  F.shown = F.shown or {}
  VRFW.host.wrap("UpdateSkillDetailInfoWindow", function(orig)
    return function(skill, slot, ...)
      local shown = type(slot) == "number" and F.shown[slot] or nil
      if shown == nil or type(funcLuaCommand) ~= "function" then
        return orig(skill, slot, ...)
      end
      local listed = VRFW.host.command(F.GET_SKILL, shown.hdl, slot)
      if (VRFW.ids.unsigned(listed) ~= VRFW.ids.unsigned(skill) and VRFW.ids.unsigned(shown.move) ~= VRFW.ids.unsigned(skill)) then
        return orig(skill, slot, ...)
      end
      return orig(shown.move, shown.slot, ...)
    end
  end)

  -- Row instance command.
  F.AI_USE_GET = 232181607
  F.AI_USE_SET = 139872667              -- (charaStHdl, list position, allowed): writes the save
  F.SET_SKILL = VRFW.commands.SET_SKILL              -- (charaStHdl, move, list position): swap, writes the save
  F.LIST_POSITION_OF = 26437624
  F.AI_TOGGLE_FUNCTION = 2941571381     -- OnFunctionCommon id of the AI-use toggle
  F.DETAIL_PAGE_FUNCTION = 678847225    -- OnFunctionCommon id of the move detail's next page
  F.PLAY_SOUND = VRFW.commands.SND_PLAY_SE
  F.CANNOT_SOUND = VRFW.name_ids.sy0004

  local function SkillLayer()
    local layer = g_useFormationCharaSkillLayer
    return type(layer) == "number" and layer or nil
  end

  -- card and projected row ({move, position, slot}) shown by `instance` of this VM's rows, or nil
  local function RowOfInstance(call, instance)
    local shown = type(instance) == "number" and F.shown[instance] or nil
    if shown == nil then
      return nil
    end
    local ok, rows = pcall(F.rows, call, shown.hdl)
    if not ok or type(rows) ~= "table" or rows[instance + 1] == nil then
      return nil
    end
    return shown.hdl, rows[instance + 1]
  end

  local function FocusedInstance(layer)
    if type(funcLuaMenuCommand) ~= "function" then
      return nil
    end
    return VRFW.focus.get(layer)
  end

  -- While a projected row runs, the AI-use toggle is hidden for a move with no list position.
  F.hide_ai_toggle = false
  VRFW.host.wrap("IsAiSkillSettingsEnable", function(enabled)
    return function(...)
      if F.hide_ai_toggle then
        return false
      end
      return enabled(...)
    end
  end, {id = "VictoryRoadDeluxe.player_page_ai_toggle"})

  -- Runs fn(...) with the reads and writes of card `hdl` at `instance` answered for its projected `row`.
  local function WithRowSource(call, hdl, instance, row, fn, ...)
    local position = row.position
    if F.row_locked(row) then
      position = nil
    end
    local function answer(nxt, cmd, a, b, ...)
      if a == hdl and b == instance then
        if cmd == F.AI_USE_GET or cmd == F.AI_USE_SET then
          if position == nil then
            return nil
          end
          return nxt(cmd, a, position, ...)
        end
        if cmd == F.GET_SKILL then
          return row.move
        end
      end
      return nxt(cmd, a, b, ...)
    end
    F.raw_call = call
    F.hide_ai_toggle = position == nil
    local results = table.pack(pcall(VRFW.host.with_commands, {[F.AI_USE_GET] = answer, [F.AI_USE_SET] = answer, [F.GET_SKILL] = answer}, fn, ...))
    F.raw_call = nil
    F.hide_ai_toggle = false
    if not results[1] then
      error(results[2], 0)
    end
    return table.unpack(results, 2, results.n)
  end

  VRFW.host.wrap("OnChangeFocusCommon", function(orig)
    return function(a1, ...)
      local layer = SkillLayer()
      if layer == nil or a1 ~= layer or type(funcLuaCommand) ~= "function" then
        return orig(a1, ...)
      end
      local call = funcLuaCommand
      local instance = FocusedInstance(layer)
      local hdl, row = RowOfInstance(call, instance)
      if row == nil then
        return orig(a1, ...)
      end
      return WithRowSource(call, hdl, instance, row, orig, a1, ...)
    end
  end)

  VRFW.host.wrap("OnFunctionCommon", function(orig)
    return function(a1, ...)
      local layer = SkillLayer()
      if (a1 ~= F.AI_TOGGLE_FUNCTION and a1 ~= F.DETAIL_PAGE_FUNCTION) or layer == nil
          or type(funcLuaCommand) ~= "function" then
        return orig(a1, ...)
      end
      local call = funcLuaCommand
      local instance = FocusedInstance(layer)
      local hdl, row = RowOfInstance(call, instance)
      if row == nil then
        return orig(a1, ...)
      end
      return WithRowSource(call, hdl, instance, row, orig, a1, ...)
    end
  end)

  -- Handles the swap.
  VRFW.host.wrap("OnEnterCommon", function(orig)
    return function(a1, a2, ...)
      local layer = SkillLayer()
      if layer == nil or a1 ~= layer or type(a2) ~= "number" or type(funcLuaCommand) ~= "function" then
        return orig(a1, a2, ...)
      end
      local call = funcLuaCommand
      local hdl, row = RowOfInstance(call, a2)
      if row == nil then
        return orig(a1, a2, ...)
      end
      -- A level-locked row is neither held nor a target.
      if F.row_locked(row) or (row.move ~= 0 and row.position == nil) then
        pcall(call, F.PLAY_SOUND, F.CANNOT_SOUND)
        return
      end
      local function swap(nxt, cmd, card, move, instance, ...)
        if type(instance) ~= "number" or instance < 0 or instance >= F.ROW_COUNT then
          return nxt(cmd, card, move, instance, ...)
        end
        local okRows, rows = pcall(F.rows, call, card)
        local target = (okRows and type(rows) == "table") and rows[instance + 1] or nil
        local from = VRFW.host.command(F.LIST_POSITION_OF, card, move)
        if target == nil or target.position == nil or type(from) ~= "number" or from < 0 or from >= F.ROW_COUNT then
          CommonLog("PlayerPage fantasy moves: swap refused", tostring(move), tostring(instance))
          VRFW.host.command(F.PLAY_SOUND, F.CANNOT_SOUND)
          return false
        end
        local results = table.pack(nxt(cmd, card, move, target.position, ...))
        F.rows_changed()
        return table.unpack(results, 1, results.n)
      end
      return VRFW.host.with_commands({[F.SET_SKILL] = swap}, orig, a1, a2, ...)
    end
  end)
end
end
