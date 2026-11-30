-- ability_learning_board_menu: the bean slot shows «the beans have no effect» in a general window instead of the bean menu
-- and ends like the retail one (board active, notices 7 and 8).
do
  VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
  VictoryRoadDeluxe.training_beans = VictoryRoadDeluxe.training_beans or {}
  local Beans = VictoryRoadDeluxe.training_beans
  Beans.BEANS_OFF = @crc:CMND_VICTORYROADDELUXE_TRAINING_BEANS_OFF@
  Beans.TEXT_GET = @crc:CMND_TEXT_GET@              -- (text id) -> the text in the game's language
  Beans.MESSAGE = @crc:VictoryRoadDeluxe.TrainingBeansOff@  -- menu_text row of Framework/Texts/Training/training.toml
  Beans.BOARD_MENU = @crc:ability_learning_board_menu@
  Beans.BOARD_NOTICE = 1340085986
  Beans.NOTICE_SET_DONE = 7
  Beans.NOTICE_EFFECT_DONE = 8
  Beans.PLAY_SOUND = @crc:CMND_SND_PLAY_SE@
  Beans.SOUND_REFUSED = @crc:sy0003@
  Beans.WINDOW_BUSY = 898725220                     -- general window: still opening
  Beans.WINDOW_CLOSED = 682363669                   -- general window: closed
  Beans.WINDOW_WAIT = 600

  function Beans.off()
    local off = VRFW.host.command(Beans.BEANS_OFF)
    return off == true
  end

  function Beans.message_text()
    local text = VRFW.host.command(Beans.TEXT_GET, Beans.MESSAGE)
    if type(text) == "string" and text ~= "" then
      return text
    end
    return nil
  end

  -- Shows the no-effect message inside the board's coroutine 7.
  function Beans.show_no_effect()
    local text = Beans.message_text()
    VRFW.menu_input.set(Beans.BOARD_MENU, false)
    if text ~= nil and GENERAL_WINDOW ~= nil and GENERAL_WINDOW.ReserveGeneralWindow ~= nil then
      GENERAL_WINDOW.ReserveGeneralWindow("", "", "", text, 0, 0, 0, 0, 0, false)
      funcLuaCommand(Beans.PLAY_SOUND, Beans.SOUND_REFUSED)
      local frames = 0
      waitFalse(function()
        frames = frames + 1
        return funcLuaCommand(Beans.WINDOW_BUSY) and frames < Beans.WINDOW_WAIT
      end)
      waitTrue(function()
        frames = frames + 1
        return funcLuaCommand(Beans.WINDOW_CLOSED) or frames >= Beans.WINDOW_WAIT
      end)
    else
      funcLuaCommand(Beans.PLAY_SOUND, Beans.SOUND_REFUSED)
    end
    VRFW.menu_input.set(Beans.BOARD_MENU, true)
    funcLuaMenuCommand(Beans.BOARD_NOTICE, Beans.NOTICE_SET_DONE)
    funcLuaMenuCommand(Beans.BOARD_NOTICE, Beans.NOTICE_EFFECT_DONE)
  end

  -- Wraps the beans menu opener (VRFW.host.wrap keeps one wrapper per VM).
  VRFW.host.wrap("OpenBeansSetMenu_Coroutine", function(previous)
    return function(...)
      if not Beans.off() then
        return previous(...)
      end
      return Beans.show_no_effect()
    end
  end, {id = "VictoryRoadDeluxe.training_beans_open"})
end
