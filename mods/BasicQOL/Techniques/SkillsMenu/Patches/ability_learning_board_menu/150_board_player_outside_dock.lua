-- BasicQOL skill board: a player who is in no slot of the given team (the board opened from the player bank) still
-- gets his card drawn; the game answers no slot for him and its card function stops on the missing number.
BasicQOL = BasicQOL or {}
if BasicQOL.board_outside_dock == nil then
  local B = {
    -- The slot number the game's card function reads as «not in the team»: the card shows the player's best position.
    SLOT_OUTSIDE_TEAM = 255,
    logged = false,
  }
  BasicQOL.board_outside_dock = B

  -- (player, shown team set, team type, formation, slot, scout)
  VRFW.host.wrap_once("UpdateAbilityLearningBoardCharaCard", "BasicQOL.board_outside_dock",
    function(prev, player, team_set, team_type, formation, slot, ...)
      if type(slot) ~= "number" then
        if not B.logged then
          B.logged = true
          VRFW.logger.new("BasicQOL bank_popup")("board card: player not in the team", team_set, "type", team_type,
            "player", player, "slot", tostring(slot), "->", B.SLOT_OUTSIDE_TEAM)
        end
        slot = B.SLOT_OUTSIDE_TEAM
      end
      return prev(player, team_set, team_type, formation, slot, ...)
    end)
end
