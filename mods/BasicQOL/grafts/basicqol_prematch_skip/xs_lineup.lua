@STATE@
-- The lineup screens after X was held: the match BGM starts, the screens are skipped and the kick-off follows.
local S = BasicQOL.prematch_skip
-- Unnamed game command: start the match BGM.
local MATCH_BGM = 1904593249
-- Parameter the game sets when the own lineup screen closes (the rival lineup was shown).
local RIVAL_SHOWN = 1776220081

-- The lineup group closes the retail way after a skip (StartGoToSoccerGame: layer 0 fades to black, already black after
-- X, then the common timer and the group close). From there layer 0 is the game's, as after a retail lineup: the kick-off
-- state (soccerscene::RestartState, Match.RestartStateUpdate) fades every layer in (FadeInAll 0x1752120) once its
-- loading gates pass and its camera is set. A fade in of our own before it (the match HUD's OnInit did one until
-- 2026-11-29) shows the pitch, dimmed and without HUD, under the camera the scene holds while the kick-off loads. The old direct-jump close ran the same two calls from this Step
-- without the retail coroutine; it was the last lineup step logged before the game died on 2026-11-19 (free match).
local closing = false

VRFW.host.wrap_once("OnLayerLoadCompleted", "BasicQOL.prematch_skip", function(prev_loaded, ...)
  local go = S.get(S.GO) == 1
  local jump = go and S.get(S.JUMP) == 1
  if go then
    VRFW.param.set(RIVAL_SHOWN, true, "plain")
    VRFW.host.command(MATCH_BGM)
    S.log("match BGM started (lineup screens skipped)")
    if S.get(S.COVER) == 1 then
      VRFW.host.command(S.FADE, 1, 0)   -- layer 0 black at once: the state retail GoToSoccerGame leaves
      S.uncover(0, "lineup screens (layer 0 black)")
    end
  end
  S.disarm("lineup screens")
  if not go then
    return prev_loaded(...)
  end
  if jump then
    S.trail_start("lineup screens skipped (direct jump): the group closes the retail way under black")
  else
    S.log("lineup screens skipped -> kick-off")
  end
  closing = true
  StartGoToSoccerGame()
end)

-- Keeps the cover black while the lineup layers load; after a skip, logs the retail close as it goes.
local function lineup_step(prev)
  return function(...)
    local ok, err = pcall(function()
      if S.get(S.GO) == 1 and S.get(S.COVER) == 1 then
        S.cover(0)
        S.hold()
      end
    end)
    if not ok then
      S.log("lineup step error", tostring(err))
    end
    if closing then
      S.trail("lineup Step: GoToSoccerGame running (layer 0 fade, then the group close)")
    end
    return prev(...)
  end
end
VRFW.host.wrap("Step", lineup_step)
