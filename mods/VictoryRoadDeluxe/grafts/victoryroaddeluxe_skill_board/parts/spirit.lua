-- The Spirit part of victoryroaddeluxe_skill_board_menu: the pairs of the Mix half. The Mix picker lists the create
-- entries first (the board gives a free copy of each and sets their UI flag while it is open); a create entry makes a
-- miximax (the partner, then the move he passes on) or a change mode (the partner) through the Spirit part's
-- commands (Framework/Features/Spirit); emptying a Mix half that holds a pair undoes the pair. The partner is picked in the
-- game's own character bank (VRFW.bank_pick: its filters and name search, the refused partners greyed); for a miximax
-- his set and the move too: the pressed partner's sets show first (bank sets, M1) and, as CharacterReforged did, his
-- page beside the list turns to the move rows of the set picked, the
-- cursor keeps to the moves the base may learn, and the question shows the pair panel (Content/Techniques/Hypertechniques/Spirit/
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
  MIXIMAX_SET = @crc:CMND_VICTORYROADDELUXE_MIXIMAX_SET@,                -- (base, partner, move, 0, partner set[, base set]) -> code (0 = made)
  MIXIMAX_GET = @crc:CMND_VICTORYROADDELUXE_MIXIMAX_GET@,                -- (base) -> partner handle, partner character (the set he wears)
  MIXIMAX_CLEAR = @crc:CMND_VICTORYROADDELUXE_MIXIMAX_CLEAR@,            -- (base) -> ok (the set he wears)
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
  NEW_SET = @crc:VictoryRoadDeluxe.SkillBoardMixNewSet@,
}
-- The sentence of each refusal code MIXIMAX_MOVES answers for a partner move (Spirit/Scripts/lib/miximax_learnable.lua:
-- 1 the base has it, 2 a real skill, 3 locked at the partner's level).
local MOVE_REFUSAL_TEXT = {
  [1] = @crc:VictoryRoadDeluxe.SkillBoardMixMoveKnown@,
  [2] = @crc:VictoryRoadDeluxe.SkillBoardMixMoveRealSkill@,
  [3] = @crc:VictoryRoadDeluxe.SkillBoardMixMoveLocked@,
}
-- The carrier kinds SLOT_OF answers.
local CARRIER = {MIXIMAX = 1, CHANGE = 2}
-- MIXIMAX_CANDIDATES' code when no saved card can be the partner (Spirit/Scripts/miximax.lua).
local MIXIMAX_NO_PARTNER = 23
-- The partner pick's values (in one table: the screen chunk is near Lua's 200 locals): the hex digits of one packed
-- handle or text id in a candidates answer (Spirit/Scripts/pairing.lua Pairing.Pick), the values before the cards of
-- one of its refusal groups, the CHARA_STATUS field of a card's character, and pick_partner's code when the
-- candidates command itself failed (it answers false, never a code: no pair rule refused anything, so the player is told the list could not be read, never «this pair cannot be made»).
local PICK = {DIGITS = 8, GROUP_HEAD = 4, CHARA_FIELD = 1, FAILED = -1}

local function unsigned(v)
  return VRFW.ids.unsigned(tonumber(v) or 0)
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

-- The refused cards of a candidates answer (Spirit/Scripts/pairing.lua Pairing.Refusals: per group the text id, the
-- characters of {1} and {2}, the number of cards, the cards) as VRFW.bank_pick's `refusals`.
local function refusals_of(answer)
  local values, out, at = unpacked(answer), {}, 1
  while values[at + PICK.GROUP_HEAD - 1] ~= nil do
    local first, second, last = values[at + 1], values[at + 2], at + PICK.GROUP_HEAD - 1 + values[at + 3]
    local cards = {}
    for i = at + PICK.GROUP_HEAD, last do
      cards[#cards + 1] = values[i]
    end
    out[#out + 1] = {text = Board.text(values[at], first ~= 0 and chara_name(first) or "", second ~= 0 and chara_name(second) or ""),
      cards = cards}
    at = last + 1
  end
  return out
end

-- Why a candidates answer refuses the shown player himself: the sentence of its group without cards, or nil.
local function base_refusal_of(answer)
  for _, group in ipairs(refusals_of(answer)) do
    if #group.cards == 0 then
      return group.text
    end
  end
  return nil
end

-- The partner the player picks in the character bank among the candidates `command` allows for the shown player
-- (one command answer, read once per pick): {hdl, chara, move}, false when he backs out, nil and the command's code
-- when there is none (PICK.FAILED when the command failed), with the sentence of a refusal of the shown player himself and the set
-- of his it is about (0 = his own card). A refused candidate says his reason when pressed.
-- `cover`: the move list still open over the board (Board.open_child_menu with `held`), closed by the bank pick once
-- the bank is up, or here when there is no candidate; the board, hidden under it, comes back here either way. `step`: optional {moves, confirm, sets, pair_preview} of VRFW.bank_pick.run (the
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
    return nil, code, base_refusal_of(answer[4]), tonumber(answer[5]) or 0
  end
  local allowed, is_allowed = unpacked(answer[3]), {}
  for _, hdl in ipairs(allowed) do
    is_allowed[hdl] = true
  end
  local pick, move, set = VRFW.bank_pick.run({base = chara, cards = allowed, refusal = Board.text(SPIRIT_TEXT.PARTNER_REFUSED),
    refusals = refusals_of(answer[4]), screen = VRFW.crc32(Board.STEM), cover = cover, models = Board.MODEL.models, layers = Board.MODEL.layers,
    moves = step and step.moves, confirm = step and step.confirm, sets = step and step.sets,
    pair_preview = step ~= nil and step.pair_preview})
  -- the bank closed the cover once its card list was up: the board comes back now, after the bank
  Board.close_cover(cover)
  local hdl = unsigned(pick)
  if not is_allowed[hdl] or (step ~= nil and unsigned(move) == 0) then
    return false
  end
  return {hdl = hdl, chara = unsigned(VRFW.host.command(VRFW.commands.CHARA_STATUS, hdl, PICK.CHARA_FIELD)), move = unsigned(move),
    set = tonumber(set) or 0}
end

-- Stores the miximax of the shown player with `partner` ({hdl, move, set[, pure]}) in the set he plays. A miximax belongs
-- to a set on both sides, never to the player himself (owner 2026-12-15): the partner picked with his own card (he has no
-- set yet) gets a new set, a copy of what he wears (`pure`: of his own card as it is with no set, a set file's import). The base's set (owner 2026-12-21, docs/plans/bank-sets.md §5b):
-- the set a bank screen edits; else his team slot's in the team in use, copied first when other teams play it too (the
-- miximax is that team's alone), a new «Miximax: <partner>» build (his miximax extra build, a copy of what he wears)
-- when the slot names none (a normal set when that partner's build holds his other miximax); a base in no team, or on his own card in a bank, gets that new build outside any team.
-- Each wears his set while the pair is checked and stored (the partner's moves are the set's; the base's Mix slot
-- takes the carrier), then what he wore before. Answers the Set code, the base's set and whether that set was made
-- outside any team for it.
local function store_miximax(partner)
  local TL, B = VRFW.team_loadout, VictoryRoadDeluxe.card_builds
  local partner_set, made_set = partner.set, false
  if partner_set == 0 then
    local slot, why = nil, "no card builds"
    if B ~= nil and (not partner.pure or TL.set_wear(partner.hdl, TL.OWN_CARD)) then
      slot, why = B.create_copy(partner.hdl)
    end
    if slot == nil then
      if partner.pure then TL.set_wear(partner.hdl, nil) end
      Board.log("miximax partner: no new set:", tostring(why))
      return -1, 0
    end
    partner_set, made_set = slot, true
  end
  local worn, why = TL.set_wear(partner.hdl, partner_set)
  if not worn then
    Board.log("miximax partner set", partner_set, "not worn:", tostring(why))
    if partner.pure then TL.set_wear(partner.hdl, nil) end
    if made_set then TL.set_delete(partner.hdl, partner_set) end
    return -1, 0
  end
  local function make(hdl)
    if B == nil then return nil end
    local slot, how = B.create_extra(hdl, "miximax", partner.hdl)
    return slot, how == "set"
  end
  local code, base_made = -1, false
  local base_set, how, undo = TL.own_build(chara, make)
  if base_set ~= nil then
    Board.log("miximax base set", base_set, how)
    code = tonumber((VRFW.host.command(SPIRIT.MIXIMAX_SET, chara, partner.hdl, partner.move, 0, partner_set, base_set))) or -1
    if code ~= 0 and undo ~= nil then undo() end
  else
    local slot, plain = make(chara)
    local base_worn = slot ~= nil and TL.set_wear(chara, slot) == true
    Board.log("miximax base in no team: new set", tostring(slot), plain and "set" or "extra build", base_worn and "worn" or "not worn")
    if base_worn then
      base_set, base_made = slot, true
      code = tonumber((VRFW.host.command(SPIRIT.MIXIMAX_SET, chara, partner.hdl, partner.move, 0, partner_set, slot))) or -1
      TL.set_wear(chara, nil)
    end
    if slot ~= nil and code ~= 0 then (plain and TL.set_delete or TL.extra_delete)(chara, slot) end
  end
  TL.set_wear(partner.hdl, nil)
  if code ~= 0 and made_set then
    -- the pair was not stored: the set made for it goes again
    TL.set_delete(partner.hdl, partner_set)
  end
  return code, base_set or 0, base_made
end

-- The shown player can take no partner. He is the partner of another pair himself (`why`, the sentence; `set`, the set
-- of his that pair locks): the lock notice of the banks with that sentence (both cards and «Revoke», which undoes the
-- pair); any other reason: the OK notice `text`.
local function refuse_pick(text, why, set)
  local locks = VictoryRoadDeluxe.partner_locks
  local notice = why and locks.notice(chara, set) or nil
  if notice == nil then
    refuse_with(why or text)
    return
  end
  Board.sound("REFUSED")
  notice.text = why
  locks.show_notice(Board.STEM, chara, set, notice)
end

local function make_miximax(cover)
  -- the partner, his set and the move he passes on, all in the bank; the question (with the pair panel) is asked there by
  -- the pair dialog (Spirit/Patches/all/950_pair_dialog.lua)
  local partner, code, why, locked_set = pick_partner(SPIRIT.MIXIMAX_CANDIDATES, cover, {pair_preview = true, moves = {command = SPIRIT.MIXIMAX_MOVES,
    reasons = MOVE_REFUSAL_TEXT}, confirm = {text = SPIRIT_TEXT.ASK_MIXIMAX,
    dialog = VictoryRoadDeluxe.pair_dialog.ID},
    sets = true})
  if partner == nil then
    refuse_pick(Board.text(code == PICK.FAILED and SPIRIT_TEXT.FAILED or code == MIXIMAX_NO_PARTNER and SPIRIT_TEXT.NO_PARTNER
      or SPIRIT_TEXT.REFUSED), why, locked_set)
  end
  if not partner then
    return
  end
  local base_set, base_made
  code, base_set, base_made = store_miximax(partner)
  Board.log("miximax", VRFW.ids.hex_text(chara), "set", base_set, VRFW.ids.hex_text(partner.hdl), VRFW.ids.hex_text(partner.move),
    "set", partner.set, "code", code)
  if code ~= 0 then
    refuse_with(Board.text(SPIRIT_TEXT.REFUSED))
    return
  end
  VictoryRoadDeluxe.pair_dialog.prepare()   -- the first pair of the save: the board can show a lock notice from now on
  Board.sound("DECIDE")
  Board.miximax_scene_play(base_set ~= 0 and base_set or nil)
  if base_made then
    -- his own card stays as it was: the new set holds the pair (the set cards of the bank show it)
    VRFW.question.notice(Board.text(SPIRIT_TEXT.NEW_SET, chara_name(partner.chara)))
  end
end

local function make_change(cover)
  local partner, code, why, locked_set = pick_partner(SPIRIT.CHANGE_CANDIDATES, cover)
  if partner == nil then
    refuse_pick(Board.text(code == PICK.FAILED and SPIRIT_TEXT.FAILED or SPIRIT_TEXT.NO_PARTNER), why, locked_set)
  end
  if not partner then
    return
  end
  if not VRFW.question.ask(Board.text(SPIRIT_TEXT.ASK_CHANGE, chara_name(partner.chara))) then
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
--- Stores the shown player's miximax with `partner` ({hdl, move, set[, pure]}) in the set he plays now, as a pair made
--- on the board does (a set file's import, parts/player_sets.lua): the Set code (0 = made), his set, whether that set was
--- made outside any team for it.
Board.spirit_store_miximax = store_miximax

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

-- The face of a pair's partner as the Spirit card draws it (victoryroaddeluxe_spirit_hud/spirit_card.lua): the
-- character of his card `param`, else the stored `character` (0 = none).
local function partner_face(param, character)
  local face = VRFW.host.command(VRFW.commands.PARAM_TO_CHARA, unsigned(param))
  if type(face) == "number" and face ~= 0 then
    return unsigned(face)
  end
  return unsigned(character)
end

--- The shown player's miximax when `move` is the Mix slot's miximax entry: {partner, move, chara, phdl, face, best,
--- inactive, element} (inactive: the reason the match gives him no fusion, "" while it does; face: the partner's
--- character the card and the Mix half show). The one source of the miximax partner on this screen: the card on the
--- right and the Mix half on the left (until 2026-12-18 the half read the stored partner character, which named
--- another character than the card: Arion's face on a miximax with Axel, owner install 185). Asked when the row or
--- the card is drawn, never per frame.
function Board.spirit_fusion(move)
  local _, _, carrier = VRFW.host.command(SPIRIT.SLOT_OF, move)
  if tonumber(carrier) ~= CARRIER.MIXIMAX then
    return nil
  end
  local exists, partner, passed, _, partner_chara, best, partner_handle, _, _, in_team, element =
    VRFW.host.command(@crc:CMND_VICTORYROADDELUXE_MIXIMAX_FUSION_GET@, chara)
  if exists ~= true then
    return nil
  end
  local f = {partner = partner or 0, move = unsigned(passed or 0), chara = partner_chara or 0, best = best == true,
    phdl = type(partner_handle) == "number" and partner_handle or 0, element = tonumber(element) or 0,
    inactive = type(in_team) == "string" and in_team or ""}
  if f.phdl == 0 then
    local handle = VRFW.host.command(SPIRIT.MIXIMAX_GET, chara)
    f.phdl = type(handle) == "number" and handle or 0
  end
  f.face = partner_face(f.partner, f.chara)
  return f
end

--- The partner whose face and name the Mix half shows for `move`: { character, name } of its miximax partner (the
--- card's, Board.spirit_fusion) or its change mode partner (by his card, as the card draws him), nil when the Mix half
--- holds a move of its own (an awakening) or no pair.
function Board.spirit_mix_partner(move)
  local _, _, carrier = VRFW.host.command(SPIRIT.SLOT_OF, move)
  carrier = tonumber(carrier) or 0
  local face = 0
  if carrier == CARRIER.MIXIMAX then
    local f = Board.spirit_fusion(move)
    face = f ~= nil and f.face or 0
  elseif carrier == CARRIER.CHANGE then
    local exists, param, character = VRFW.host.command(SPIRIT.CHANGE_GET, chara)
    face = exists == true and partner_face(param, character) or 0
  end
  if face == 0 then
    return nil
  end
  return {character = face, name = chara_name(face)}
end

--- The pair the shown player's Mix half holds: the command that undoes it and the partner's character (the one the
--- half shows); nil when the Mix half holds no pair (empty, or a move of its own such as an awakening).
function Board.spirit_mix_pair(move)
  local _, _, carrier = VRFW.host.command(SPIRIT.SLOT_OF, move)
  carrier = tonumber(carrier) or 0
  local clear = nil
  if carrier == CARRIER.MIXIMAX and unsigned(VRFW.host.command(SPIRIT.MIXIMAX_GET, chara)) ~= 0 then
    clear = SPIRIT.MIXIMAX_CLEAR
  elseif carrier == CARRIER.CHANGE and VRFW.host.command(SPIRIT.CHANGE_GET, chara) == true then
    clear = SPIRIT.CHANGE_CLEAR
  end
  if clear == nil then
    return nil
  end
  local partner = Board.spirit_mix_partner(move)
  return clear, partner ~= nil and partner.character or 0
end

--- Undoes the pair of the shown player's Mix half after a yes (inside the screen's action coroutine): answers true
--- when it was undone (the Spirit part empties the Mix slot with it).
function Board.spirit_undo_pair(clear, partner_chara)
  if not VRFW.question.ask(Board.text(SPIRIT_TEXT.ASK_UNDO, chara_name(partner_chara))) then
    Board.sound("BACK")
    return false
  end
  local done, own_build = VRFW.host.command(clear, chara)
  done = done == true
  if done then VictoryRoadDeluxe.card_builds.keep_extra(chara, own_build) end
  Board.log("pair undone", VRFW.ids.hex_text(chara), tostring(done))
  if not done then
    Board.sound("REFUSED")
  end
  return done
end
