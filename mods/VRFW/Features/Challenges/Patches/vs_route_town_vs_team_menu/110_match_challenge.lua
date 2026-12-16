if VRFW.match_challenge ~= nil then
  local C = {
    STEM = "vs_route_town_vs_team_menu",
    BUTTON = 2055576472, BUTTON_TEXTS = {VRFW.name_ids._text_cmd_on01, VRFW.name_ids._text_cmd_off01}, START_TEXT = 3646324900,
    UNMET_TEXT = 3503321613,                             -- crc32("vrfw_mc_unmet_start"), Features/Challenges/Texts/match_challenge.toml
  }

  -- the board piece's match as the retail screen resolved it in its OnInit (host locals n = piece, n2 = game,
  -- n6 = difficulty); nil when the screen shows no board piece (INAROGUE sets n = 0)
  local function match()
    local L = VRFW.host.locals(C.STEM)
    if L == nil then
      return nil
    end
    local piece, game, diff = L.n, L.n2, L.n6
    if type(piece) ~= "number" or piece == 0 or type(game) ~= "number" or game == 0 or type(diff) ~= "number" then
      return nil
    end
    return game, diff
  end

  -- the screen's match challenge against the active dock (VRFW.match_challenge.status), nil = no piece or no challenge
  local function status()
    local game, diff = match()
    if game == nil then
      return nil
    end
    return VRFW.match_challenge.status(game, 0, diff), game, diff
  end

  -- the start button's label: "Requirements missing" while the dock does not meet the challenge, else the retail one
  local function label()
    local st = status()
    if st == nil then
      return
    end
    local s = VRFW.host.command(VRFW.commands.TEXT_GET, st.ok and C.START_TEXT or C.UNMET_TEXT)
    if type(s) ~= "string" then
      return
    end
    for _, t in ipairs(C.BUTTON_TEXTS) do
      VRFW.host.menu_command(VRFW.commands.SET_MENU_TEXT_STRING, C.BUTTON, t, s)
    end
  end

  -- Both points go through the screen's host (VRFW.host.on), never a wrapper set on the global: a later patch of this
  -- stem redefines OnInit and OnDecideFocus (the INAROGUE VS graft's promoted copies), which drops a plain wrapper and
  -- let a heroic battle start unchecked (owner log 2026-12-10); the host hooks the new function again.
  if VRFW.host ~= nil then
    -- the VS screen opens: the last match's aura rules are disarmed and the route slots installed
    VRFW.host.on(C.STEM, "OnInit", {
      id = "VRFW.match_challenge_vs_init", phase = "before",
      fn = function()
        VRFW.host.command(VRFW.match_challenge.AURAS_DISARM)
        if VRFW.route_slots ~= nil then
          pcall(VRFW.route_slots.install)   -- an extended node's slot and clear bits (036_route_slots.lua)
        end
      end,
    })
    -- «Empezar partido»: a dock that breaks the challenge is refused with the error sound and the team warning window,
    -- a met one arms the challenge's aura and move rules; one log line per start with the verdict
    VRFW.host.on(C.STEM, "OnDecideFocus", {
      id = "VRFW.match_challenge_vs_start", phase = "before",
      fn = function()
        local game, diff = match()
        if game == nil then
          return nil
        end
        local met = VRFW.match_challenge.gate(game, 0, diff)
        VRFW.match_challenge.log("vs screen start", "game", game, "difficulty", diff or "-", met and "met" or "refused")
        if not met then
          return VRFW.host.HALT
        end
        return nil
      end,
    })
    VRFW.host.on(C.STEM, "OnSetupLayer", {
      id = "VRFW.match_challenge_vs_button", phase = "after",
      fn = function(_, a1)
        if a1 == C.BUTTON then
          label()
        end
      end,
    })
    VRFW.host.on(C.STEM, "SetTeamDockFormation", {
      id = "VRFW.match_challenge_vs_dock", phase = "after",
      fn = function()
        label()
      end,
    })
  end
end
