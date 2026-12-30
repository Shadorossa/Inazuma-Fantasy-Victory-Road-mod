-- lua_patch.scope: lazy
-- audio_engine (VRFW, sound type): a player's technique shout played from a menu, VRFW.shout.
if VRFW.shout == nil then
  local M = {
    BANK_PATH = "common/sound_asset/<VLG>/",   -- the folder of the voice the game speaks (the avatar editor's own path)
    TRIES = 60,                                -- the frames a play waits for the bank it has just loaded
  }
  --- Advanced: Namespace of the technique shouts a menu plays.
  VRFW.shout = M

  local bank, sound   -- the voice bank this VM holds (its path) and the shout that sounds (its sound handle)

  local function ask(name, ...)
    return VRFW.host.command(VRFW.commands[name], ...)
  end

  local function stop()
    if sound ~= nil then
      ask("SND_STOP", sound)
      sound = nil
    end
  end

  --- Advanced: Whether player `who` (a character handle, a card or a chara_base id) shouts special move `move`.
  function M.has(who, move)
    return ask("VRFW_SOUND_SHOUT", who, move) == true
  end

  --- Advanced: Cuts the shout that sounds and gives back the voice bank it came from.
  function M.release()
    stop()
    if bank ~= nil then
      ask("SND_UNLOAD", bank)
      bank = nil
    end
  end

  --- Advanced: Plays player `who`'s shout of move `move`, cutting the one that sounds; true when it sounds. `wait` lets a frame pass while the bank loads.
  function M.play(who, move, wait)
    local cue, name = ask("VRFW_SOUND_SHOUT_CUE", who, move)
    if type(cue) ~= "number" then
      return false
    end
    stop()
    local path = M.BANK_PATH .. name
    if bank ~= path then
      M.release()
      ask("SND_LOAD", path)
      bank = path
    end
    for _ = 1, wait ~= nil and M.TRIES or 1 do
      local handle = ask("SND_PLAY", cue)
      if type(handle) == "number" and handle ~= 0 then
        sound = handle
        return true
      end
      if wait ~= nil then
        wait()
      end
    end
    return false
  end
end
