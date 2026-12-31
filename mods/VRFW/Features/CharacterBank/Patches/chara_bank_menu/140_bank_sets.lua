-- Bank sets (docs/plans/bank-sets.md §4): the bank grid filters on a player's set cards (VRFW.bank_set_grid); the set
-- card pressed there is the bank's chosen set card (VRFW.bank_set_grid.chosen_card). The popup's «add to team» (select
-- mode 2, the list card held) places the player with that set; a player already in the bank's team goes in once more
-- with it (VRFW.team_loadout.place_again). A team slot that picks a set card (select mode 3) places him with that set,
-- once more beside his other appearances when he already plays in that team (owner 2026-12-02: one player several
-- times in a team, each time with another set; never one set twice, never his own example card).
-- Defines handlers only: no engine call at load time.
if VRFW.host ~= nil and VRFW.host.script() ~= nil and VRFW.bank_sets == nil then
  local STEM = VRFW.host.script()
  local ID = "VRFW.bank_sets"
  local Cmd = VRFW.commands
  local crc32 = VRFW.crc32
  local S = {
    TEAM_CARD = crc32("team00_01_chara_card_for_soccer"),   -- a team slot's card (not the leader's)
    LIST = crc32("team14_01_chara_bank_list"),
    -- the retail select modes (chara_bank_menu n18): 2 the list card held from the popup's «add to team» to a team
    -- slot; 3 a team slot picks its new card in the list (OnDecideFocus -> SwapChara on the decided card)
    HOLD_MODE = 2,
    PICK_MODE = 3,
    mode = 0,            -- the bank's select mode now
    SOUND_REFUSE = crc32("sy0003"),
    SOUND_PLACED = crc32("sy0008"),   -- the game's sound of a card that went into a team slot
    placing = nil,       -- the card mode 2 places with his set
    held = nil,          -- the set card mode 2 holds
    dock = nil,          -- the team set the bank shows (SetShowTeamDockNo)
    logger = nil,
  }
  VRFW.bank_sets = S

  local function log(...)
    S.logger = S.logger or VRFW.logger.new("VRFW bank sets")
    S.logger(...)
  end

  local function TL()
    return VRFW.team_loadout
  end

  -- The set card the last press on the filtered grid picked (VRFW.bank_set_grid); nil for none.
  local function chosen()
    return VRFW.bank_set_grid ~= nil and VRFW.bank_set_grid.chosen_card() or nil
  end

  -- A placement that did not happen is forgotten: it lives only while the team mode that asked it is on.
  local function forget_placing()
    if S.placing ~= nil then
      TL().place_set(S.placing, nil)
      S.placing = nil
    end
    S.held = nil
  end

  -- The chosen set card of the list card the bank holds: refused (false, with the refusal sound) for a miximax /
  -- change card (never in a team, owner answer 11).
  local function placeable_card()
    local r = chosen()
    if r == nil or type(GetSelectedCharaStHdlInList) ~= "function" or GetSelectedCharaStHdlInList() ~= r.handle then
      return true, nil
    end
    if r.set ~= nil and r.set.locked then
      funcLuaCommand(Cmd.SND_PLAY_SE, S.SOUND_REFUSE)
      return false, nil
    end
    return true, r
  end

  -- The set card `r` whose player already plays in the bank's team: mode 2 puts him in once more with that set
  -- (VRFW.team_loadout.place_again) where the game refuses a player twice. nil for any other card. The members are read:
  -- the game's IsCharaInTeam also counts the 5v5 team of the same dock, which keeps a player just taken out of the
  -- 11v11 team until the dock closes, and he came back as a copy of himself (player log 2026-12-30).
  local function again_card(r)
    if r == nil or r.set == nil or r.set.locked or S.dock == nil then
      return nil
    end
    for _, s in ipairs(TL().team_slots(TL().members(S.dock))) do
      if s.card == r.handle then return r end
    end
    return nil
  end

  -- True when the bank's team already plays the set of set card `r` (one set is never in one team twice).
  local function set_in_team(r)
    local grid = VRFW.bank_set_grid
    return grid ~= nil and S.dock ~= nil and grid.set_in_team(r, S.dock)
  end

  -- Places set card `r` once more in the team slot the cursor is on; plays the game's sound for the answer. True when
  -- he was placed.
  local function place_again(r)
    local place = GetFormationSelectCharaIdx()
    if GetFormationSelectCharaStHdl() == r.handle or set_in_team(r) then
      funcLuaCommand(Cmd.SND_PLAY_SE, S.SOUND_REFUSE)
      return false
    end
    local shadow, why = TL().place_again(S.dock, place, r.handle, r.set.slot)
    if shadow == nil then
      log("card", r.handle, "set", r.set.slot, "not placed again in team set", S.dock, "place", place, tostring(why))
      funcLuaCommand(Cmd.SND_PLAY_SE, S.SOUND_REFUSE)
      return false
    end
    funcLuaCommand(Cmd.SND_PLAY_SE, S.SOUND_PLACED)
    return true
  end

  VRFW.host.on(STEM, "OnInit", { id = ID .. ".open", phase = "before", fn = function()
    S.mode, S.placing, S.held, S.dock = 0, nil, nil, nil
  end })

  VRFW.host.on(STEM, "FinalizeMenu", { id = ID .. ".close", phase = "before", create = true, fn = function()
    forget_placing()
    S.mode = 0
  end })

  -- The team set the bank shows (the retail setter, before it draws it): the team mode 2 places into.
  VRFW.host.on(STEM, "SetShowTeamDockNo", { id = ID .. ".dock", phase = "before", fn = function(set)
    if type(set) == "number" then
      S.dock = set
    end
  end })

  -- Mode 2 holds the list card from its start: the placement it asks with the chosen set lives until the mode changes
  -- (placed, cancelled or left) or the bank closes. Any other mode names no set (docs/plans/bank-sets.md §7 Q2).
  VRFW.host.on(STEM, "ChangeSelectMode", { id = ID .. ".place", phase = "around", fn = function(nxt, mode, ...)
    forget_placing()
    if mode == S.HOLD_MODE then
      local ok, r = placeable_card()
      if not ok then
        return
      end
      if r ~= nil and r.set ~= nil then
        S.placing, S.held = r.handle, r
        TL().place_set(r.handle, r.set.slot)
      end
    end
    S.mode = mode
    return nxt(mode, ...)
  end })

  -- Mode 2 left after a placement again: the retail way out of the held card (its cancel), then the team drawn again.
  local function end_hold()
    ChangeSelectMode(0)
    SetIsHoldLeaderCard(IsSelectLeaderCard())
    SetFormationHoldCharaIdx(GetFormationSelectCharaIdx())
    TerminateMemberChangeMode(false, true)
    SetSelectedCharaCardBlankInList(false)
    ChangeTeamDock(S.dock)
    ChangeActiveUI(0, true)
  end

  -- Mode 3: the team slot takes the set card pressed on the filtered grid; the set plays in the team slot he lands in
  -- (TL.place_set while the retail swap runs). A miximax / change card is never placed (owner answer 11); his own card
  -- (no set yet) names no set (docs/plans/bank-sets.md §7 Q2).
  VRFW.host.on(STEM, "OnDecideFocus", { id = ID .. ".pick", phase = "around", fn = function(nxt, layer, ...)
    local r = chosen()
    if S.mode ~= S.PICK_MODE or layer ~= S.LIST or r == nil or r.set == nil then
      return nxt(layer, ...)
    end
    if r.set.locked then
      funcLuaCommand(Cmd.SND_PLAY_SE, S.SOUND_REFUSE)
      return
    end
    TL().place_set(r.handle, r.set.slot)
    local result = table.pack(pcall(nxt, layer, ...))
    TL().place_set(r.handle, nil)
    if not result[1] then
      error(result[2], 0)
    end
    return table.unpack(result, 2, result.n)
  end })

  -- Mode 3 on a set card of a player already in the bank's team: the game's swap refuses a player twice (and would
  -- only move him); the team slot that asked takes him once more with that set instead (VRFW.team_loadout.place_again).
  -- Answers the swap's code: 0 placed, 1 refused (the game plays its sound for each and goes on as after its own swap).
  VRFW.host.on(STEM, "SwapChara", { id = ID .. ".swap_again", phase = "around", fn = function(nxt, card, slot_card, ...)
    local r = chosen()
    if S.mode ~= S.PICK_MODE or r == nil or r.set == nil or r.handle ~= card or again_card(r) == nil then
      return nxt(card, slot_card, ...)
    end
    if slot_card == r.handle or set_in_team(r) then
      return 1
    end
    local shadow, why = TL().place_again(S.dock, GetFormationSelectCharaIdx(), r.handle, r.set.slot)
    if shadow == nil then
      log("card", r.handle, "set", r.set.slot, "not placed again in team set", S.dock, tostring(why))
      return 1
    end
    return 0
  end })

  -- A held set card of a player already in the team: the game refuses him on the team card; he goes in once more with
  -- that set instead. The leader card keeps the game's answer.
  VRFW.host.on(STEM, "OnEnter", { id = ID .. ".again", phase = "around", fn = function(nxt, layer, ...)
    if S.mode ~= S.HOLD_MODE or layer ~= S.TEAM_CARD or IsSelectLeaderCard() then
      return nxt(layer, ...)
    end
    local r = again_card(S.held)
    if r == nil then
      return nxt(layer, ...)
    end
    if place_again(r) then
      end_hold()
    end
  end })
end
