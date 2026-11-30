-- Game-over telop
--@lib vrfw_block_helpers.lua#Wrap
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.battle_bay_tournament_game_over = { MENU = @crc:game_over_menu@, TELOP = @crc:cmn02_03_blackbg@, CLOSE_AFTER = 6, GIVE_UP = 240,
  state = nil, steps = 0 }

-- The logger is created on first use.
function VictoryRoadDeluxe.battle_bay_tournament_over_log(...)
  VictoryRoadDeluxe.battle_bay_tournament_game_over.logger = VictoryRoadDeluxe.battle_bay_tournament_game_over.logger or VRFW.logger.new("VictoryRoadDeluxe.battle_bay_tournament")
  VictoryRoadDeluxe.battle_bay_tournament_game_over.logger(...)
end

do
  Wrap("VictoryRoadDeluxe.battle_bay_tournament_over", "OnOpenLayer", { around = function(open_layer, a1, a2, ...)
    if a1 == VictoryRoadDeluxe.battle_bay_tournament_game_over.TELOP and VictoryRoadDeluxe.battle_bay_tournament_game_over.state == nil then
      local still_in = VRFW.host.command(@crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_TOURNAMENT_STILL_IN@)
      if still_in == true then
        VictoryRoadDeluxe.battle_bay_tournament_over_log(
          "game over skipped (a league match, or a group-stage defeat that keeps the player in the run): the menu closes")
        funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, a1, a2 or 0, false)
        VictoryRoadDeluxe.battle_bay_tournament_game_over.state, VictoryRoadDeluxe.battle_bay_tournament_game_over.steps = "skip", 0
        return
      end
      VictoryRoadDeluxe.battle_bay_tournament_game_over.state = "retail"
    end
    return open_layer(a1, a2, ...)
  end })

  -- frame-calls: asks the game only in the skip and closing states (at most GIVE_UP Steps); idle frames call nothing
  Wrap("VictoryRoadDeluxe.battle_bay_tournament_over", "Step", { around = function(step, ...)
    local O = VictoryRoadDeluxe.battle_bay_tournament_game_over
    if O.state == "skip" or O.state == "closing" then
      O.steps = O.steps + 1
      if O.state == "skip" and O.steps >= O.CLOSE_AFTER then
        O.state = "closing"
        RunManageCoroutine(2)
        VictoryRoadDeluxe.battle_bay_tournament_over_log(
          "game over skipped: the retail close started after " .. O.steps .. " Steps")
      elseif O.state == "closing" and O.steps >= O.GIVE_UP then
        -- The menu did not close
        O.state = "retail"
        VictoryRoadDeluxe.battle_bay_tournament_over_log(
          "game over skip: the menu did not close in " .. O.GIVE_UP .. " Steps; the retail telop is shown")
        VRFW.host.command(VRFW.commands.FADE, 0, 0.3)
        funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, O.TELOP, 0, true)
        RunManageCoroutine(1)
      end
    end
    return step(...)
  end })
end
