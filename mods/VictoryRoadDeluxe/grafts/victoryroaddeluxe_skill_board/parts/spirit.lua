-- The Spirit part of victoryroaddeluxe_skill_board_menu: the pairs of the Mix half. The Mix picker lists the create
-- entries first (the board gives a free copy of each and sets their UI flag while it is open); a create entry makes a
-- miximax (the partner, then the move he passes on) or a change mode (the partner) through the Spirit part's
-- commands (Framework/Features/Spirit); emptying a Mix half that holds a pair undoes the pair. The partner is picked in the
-- game's own character bank (VRFW.bank_pick: its filters and name search, the refused partners greyed); for a miximax
-- his set and the move too: the pressed partner's sets show first (bank sets, M1) and, as CharacterReforged did, his
-- page beside the list turns to the move rows of the set picked, the
-- cursor keeps to the moves the base may learn, and the question shows the pair panel (Techniques/Hypertechniques/Spirit/
-- general_window: both cards, the Mix-Max glyph, the move and the stats the pair adds).
local SPIRIT = {
  SLOT_OF = @crc:CMND_VICTORYROADDELUXE_SLOT_OF@,                        -- (move) -> kind, keshin, carrier (1 miximax, 2 change mode), both
  CHANGE_ON = @crc:CMND_VICTORYROADDELUXE_CHANGE_ON@,                    -- () -> cooldown, the change mode create entry, carrier
  CHANGE_CANDIDATES = @crc:CMND_VICTORYROADDELUXE_CHANGE_CANDIDATES@,    -- (base) -> code, n, allowed, refused (packed)
  CHANGE_CREATE = @crc:CMND_VICTORYROADDELUXE_CHANGE_CREATE@,            -- (base, partner) -> code (0 = made)
  CHANGE_GET = @crc:CMND_VICTORYROADDELUXE_CHANGE_GET@,                  -- (base) -> exists, partner param, partner character, ...
  CHANGE_CLEAR = @crc:CMND_VICTORYROADDELUXE_CHANGE_CLEAR@,              -- (base) -> ok
  MIXIMAX_CANDIDATES = @crc:CMND_VICTORYROADDELUXE_MIXIMAX_CANDIDATES@,  -- (base) -> code, n, allowed, refused (packed)
  MIXIMAX_MOVES = @crc:CMND_VICTORYROADDELUXE_MIXIMAX_PARTNER_MOVES@,    -- (base, partner) -> n, n x (move, refusal) per row
  MIXIMAX_SET = @crc:CMND_VICTORYROADDELUXE_MIXIMAX_SET@,                -- (base, partner, move, 0, partner set) -> code (0 = made)
  MIXIMAX_GET = @crc:CMND_VICTORYROADDELUXE_MIXIMAX_GET@,                -- (base) -> partner handle, partner character
  MIXIMAX_CLEAR = @crc:CMND_VICTORYROADDELUXE_MIXIMAX_CLEAR@,            -- (base) -> ok
  CREATE_ENTRIES = @crc:CMND_VICTORYROADDELUXE_CREATE_ENTRIES@,          -- () -> create flag, n, n create entries
}
-- The game's item commands and the loader's UI flags the Mix picker's create entries need.
local PICKER_ITEM = {
  COUNT = @crc:CMND_GET_ITEM_NUM@,       -- (item) -> copies owned
  ADD = @crc:CMND_ADD_ITEM_ONLY@,        -- (item, n, window)
  UI_FLAG = @crc:CMND_VRFW_UI_FLAG_SET@, -- (flag, value)
}
-- The UI flag the open Mix picker set (0 = none).
local picker_flag = 0
local SPIRIT_TEXT = {
  PARTNER_REFUSED = @crc:VictoryRoadDeluxe.SkillBoardMixPartnerRefused@,
  NO_PARTNER = @crc:VictoryRoadDeluxe.SkillBoardMixNoPartner@,
  ASK_MIXIMAX = @crc:VictoryRoadDeluxe.SkillBoardMixAskMiximax@,
  ASK_CHANGE = @crc:VictoryRoadDeluxe.SkillBoardMixAskChange@,
  REFUSED = @crc:VictoryRoadDeluxe.SkillBoardMixRefused@,
  FAILED = @crc:VictoryRoadDeluxe.SkillBoardMixFailed@,
  ASK_UNDO = @crc:VictoryRoadDeluxe.SkillBoardMixAskUndo@,
}
-- The sentence of each refusal code MIXIMAX_MOVES answers for a partner move (Spirit/Scripts/lib/miximax_learnable.lua:
-- 1 the base has it, 2 a real skill).
local MOVE_REFUSAL_TEXT = {
  [1] = @crc:VictoryRoadDeluxe.SkillBoardMixMoveKnown@,
  [2] = @crc:VictoryRoadDeluxe.SkillBoardMixMoveRealSkill@,
}
-- The carrier kinds SLOT_OF answers.
local CARRIER = {MIXIMAX = 1, CHANGE = 2}
-- MIXIMAX_CANDIDATES' code when no saved card can be the partner (Spirit/Scripts/miximax.lua).
local MIXIMAX_NO_PARTNER = 23
-- The panel id of the miximax question in the partner bank (the general window draws the pair panel for it).
local MIXIMAX_PANEL = @crc:VictoryRoadDeluxe.miximax_pair_panel@
-- The partner pick's values (in one table: the screen chunk is near Lua's 200 locals): the hex digits of one packed
-- handle or text id in a candidates answer (Spirit/Scripts/pairing.lua Pairing.Pick) and the CHARA_STATUS field of a
-- card's character, and pick_partner's code when the candidates command itself failed (it answers false, never a code:
-- no pair rule refused anything, so the player is told the list could not be read, never «this pair cannot be made»).
local PICK = {DIGITS = 8, CHARA_FIELD = 1, FAILED = -1}

local function unsigned(v)
  return VRFW.ids.unsigned(tonumber(v) or 0)
end

-- The menu_text row `id` with every <KEY> of `values` replaced.
local function spirit_text(id, values)
  local s = Board.text(id)
  for key, value in pairs(values or {}) do
    s = s:gsub("<" .. key .. ">", function() return value end)
  end
  return s
end

local function chara_name(character)
  local name = VRFW.host.command(VRFW.commands.CHARA_NAME, character)
  return type(name) == "string" and name or ""
end

local function refuse_with(text)
  Board.sound("REFUSED")
  VRFW.question.notice(text)
end

-- The numbers packed as 8 hex digits each in `text`, in order.
local function unpacked(text)
  local out = {}
  if type(text) ~= "string" then
    return out
  end
  for at = 1, #text - PICK.DIGITS + 1, PICK.DIGITS do
    out[#out + 1] = unsigned(tonumber(text:sub(at, at + PICK.DIGITS - 1), 16))
  end
  return out
end

-- The partner the player picks in the character bank among the candidates `command` allows for the shown player
-- (one command answer, read once per pick): {hdl, chara, move}, false when he backs out, nil and the command's code
-- when there is none (PICK.FAILED when the command failed). A refused candidate with a refusal text of his own shows
-- that text when pressed.
-- `cover`: the move list still open over the board (Board.open_child_menu with `held`), closed by the bank pick once
-- the bank is up, or here when there is no candidate. `step`: optional {moves, confirm, sets} of VRFW.bank_pick.run (the
-- partner's set and move picked in the bank); the row then carries the picked move as `move` and the set he wore for
-- it as `set` (0 = his current build).
local function pick_partner(command, cover, step)
  local answer = table.pack(VRFW.host.command(command, chara))
  if type(answer[1]) ~= "number" then
    Board.log("partner candidates failed", VRFW.ids.hex_text(command), VRFW.ids.hex_text(chara), tostring(answer[1]))
    Board.close_cover(cover)
    return nil, PICK.FAILED
  end
  local code, count = answer[1], tonumber(answer[2]) or 0
  if code ~= 0 or count == 0 then
    Board.close_cover(cover)
    return nil, code
  end
  local allowed, is_allowed = unpacked(answer[3]), {}
  for _, hdl in ipairs(allowed) do
    is_allowed[hdl] = true
  end
  local own, pairs_of = {}, unpacked(answer[4])
  for i = 1, #pairs_of - 1, 2 do
    local text = pairs_of[i]
    own[text] = own[text] or {}
    table.insert(own[text], pairs_of[i + 1])
  end
  local refusals = {}
  for text, cards in pairs(own) do
    refusals[#refusals + 1] = {text = Board.text(text), cards = cards}
  end
  local pick, move, set = VRFW.bank_pick.run({base = chara, cards = allowed, refusal = Board.text(SPIRIT_TEXT.PARTNER_REFUSED),
    refusals = refusals, screen = VRFW.crc32(Board.STEM), cover = cover, models = Board.MODEL.models, layers = Board.MODEL.layers,
    moves = step and step.moves, confirm = step and step.confirm, sets = step and step.sets})
  local hdl = unsigned(pick)
  if not is_allowed[hdl] or (step ~= nil and unsigned(move) == 0) then
    return false
  end
  return {hdl = hdl, chara = unsigned(VRFW.host.command(VRFW.commands.CHARA_STATUS, hdl, PICK.CHARA_FIELD)), move = unsigned(move),
    set = tonumber(set) or 0}
end

-- Stores the miximax of the shown player with `partner` ({hdl, move, set}): the partner wears the set he was picked with
-- while the pair is checked and stored (its moves are the set's, docs/plans/bank-sets.md §5). Answers the Set code.
local function store_miximax(partner)
  local TL = VRFW.team_loadout
  if partner.set ~= 0 then
    local worn, why = TL.set_wear(partner.hdl, partner.set)
    if not worn then
      Board.log("miximax partner set", partner.set, "not worn:", tostring(why))
      return -1
    end
  end
  local code = tonumber((VRFW.host.command(SPIRIT.MIXIMAX_SET, chara, partner.hdl, partner.move, 0, partner.set))) or -1
  if partner.set ~= 0 then
    TL.set_wear(partner.hdl, nil)
  end
  return code
end

local function make_miximax(cover)
  -- the partner, his set and the move he passes on, all in the bank; the question (with the pair panel) is asked there
  local partner, code = pick_partner(SPIRIT.MIXIMAX_CANDIDATES, cover, {moves = {command = SPIRIT.MIXIMAX_MOVES,
    reasons = MOVE_REFUSAL_TEXT}, confirm = {text = SPIRIT_TEXT.ASK_MIXIMAX, panel = MIXIMAX_PANEL},
    sets = true})
  if partner == nil then
    refuse_with(Board.text(code == PICK.FAILED and SPIRIT_TEXT.FAILED or code == MIXIMAX_NO_PARTNER and SPIRIT_TEXT.NO_PARTNER
      or SPIRIT_TEXT.REFUSED))
  end
  if not partner then
    return
  end
  code = store_miximax(partner)
  Board.log("miximax", VRFW.ids.hex_text(chara), VRFW.ids.hex_text(partner.hdl), VRFW.ids.hex_text(partner.move), "set",
    partner.set, "code", code)
  if code ~= 0 then
    refuse_with(Board.text(SPIRIT_TEXT.REFUSED))
    return
  end
  Board.sound("DECIDE")
  Board.miximax_scene_play()
end

local function make_change(cover)
  local partner, code = pick_partner(SPIRIT.CHANGE_CANDIDATES, cover)
  if partner == nil then
    refuse_with(Board.text(code == PICK.FAILED and SPIRIT_TEXT.FAILED or SPIRIT_TEXT.NO_PARTNER))
  end
  if not partner then
    return
  end
  if not VRFW.question.ask(spirit_text(SPIRIT_TEXT.ASK_CHANGE, {NAME = chara_name(partner.chara)})) then
    Board.sound("BACK")
    return
  end
  local code = tonumber((VRFW.host.command(SPIRIT.CHANGE_CREATE, chara, partner.hdl))) or -1
  Board.log("change mode", VRFW.ids.hex_text(chara), VRFW.ids.hex_text(partner.hdl), "code", code)
  if code ~= 0 then
    refuse_with(Board.text(SPIRIT_TEXT.REFUSED))
    return
  end
  Board.sound("DECIDE")
end

--- Readies the picker of board slot `slot` before it opens: the Mix picker gets a free copy of each create entry the
--- club owns none of (the list shows owned items only) and the UI flag that lists them.
function Board.spirit_picker_open(slot)
  if slot ~= Board.MIX_SLOT then
    return
  end
  local answer = table.pack(VRFW.host.command(SPIRIT.CREATE_ENTRIES))
  local flag, count = unsigned(answer[1]), tonumber(answer[2]) or 0
  for i = 1, count do
    local entry = unsigned(answer[2 + i])
    if entry ~= 0 and (tonumber((funcLuaCommand(PICKER_ITEM.COUNT, entry))) or 0) <= 0 then
      funcLuaCommand(PICKER_ITEM.ADD, entry, 1, false)
      Board.log("create entry copy given", VRFW.ids.hex_text(entry))
    end
  end
  if flag ~= 0 then
    VRFW.host.command(PICKER_ITEM.UI_FLAG, flag, 1)
  end
  picker_flag = flag
end

--- Clears what Board.spirit_picker_open set once the picker has closed.
function Board.spirit_picker_closed()
  if picker_flag ~= 0 then
    VRFW.host.command(PICKER_ITEM.UI_FLAG, picker_flag, 0)
  end
  picker_flag = 0
end

--- Runs the creation flow of create entry `entry` for the shown player (inside the screen's action coroutine): the
--- change mode's create entry makes a change mode, any other a miximax. `cover`: the move list still open over the
--- board, so the partner's bank comes straight after the list (no frame of the board in between); the caller redraws
--- the board afterwards.
function Board.spirit_create(entry, cover)
  local _, change_entry = VRFW.host.command(SPIRIT.CHANGE_ON)
  if unsigned(change_entry) == entry then
    make_change(cover)
  else
    make_miximax(cover)
  end
end

--- The pair the shown player's Mix half holds: the command that undoes it and the partner's character; nil when the
--- Mix half holds no pair (empty, or a move of its own such as an awakening).
function Board.spirit_mix_pair(move)
  local _, _, carrier = VRFW.host.command(SPIRIT.SLOT_OF, move)
  carrier = tonumber(carrier) or 0
  if carrier == CARRIER.MIXIMAX then
    local partner, partner_chara = VRFW.host.command(SPIRIT.MIXIMAX_GET, chara)
    if unsigned(partner) ~= 0 then
      return SPIRIT.MIXIMAX_CLEAR, unsigned(partner_chara)
    end
  elseif carrier == CARRIER.CHANGE then
    local exists, _, partner_chara = VRFW.host.command(SPIRIT.CHANGE_GET, chara)
    if exists == true then
      return SPIRIT.CHANGE_CLEAR, unsigned(partner_chara)
    end
  end
  return nil
end

--- The partner whose face and name the Mix half shows for `move`: { character, name } of its miximax or change mode
--- partner, nil when the Mix half holds a move of its own (an awakening) or no pair.
function Board.spirit_mix_partner(move)
  local _, partner_chara = Board.spirit_mix_pair(move)
  partner_chara = unsigned(partner_chara)
  if partner_chara == 0 then
    return nil
  end
  return {character = partner_chara, name = chara_name(partner_chara)}
end

--- Undoes the pair of the shown player's Mix half after a yes (inside the screen's action coroutine): answers true
--- when it was undone (the Spirit part empties the Mix slot with it).
function Board.spirit_undo_pair(clear, partner_chara)
  if not VRFW.question.ask(spirit_text(SPIRIT_TEXT.ASK_UNDO, {NAME = chara_name(partner_chara)})) then
    Board.sound("BACK")
    return false
  end
  local done = VRFW.host.command(clear, chara) == true
  Board.log("pair undone", VRFW.ids.hex_text(chara), tostring(done))
  if not done then
    Board.sound("REFUSED")
  end
  return done
end
