-- The «Multi local» button of the Campaign grid and the free match grid, right of «Ajustes», and its key (RS / B): both
-- open the framework's local multiplayer side screen (VRFW.side_select, docs/framework/local-multiplayer-sides.md) over
-- the grid. The free match takes people on both sides, a run only in the player's team. The button shows and hides with
-- the settings button (run_settings.lua, roster.lua, the free match's FREE_HIDE of screen.lua) and is away while the
-- custom team pick is up, whose accept is the same key (graft victoryroaddeluxe_battle_bay_tournament, grid.lua).
--@lib vrfw_block_helpers.lua#Wrap
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.battle_bay_local_sides = {
  BUTTON = @crc:victoryroaddeluxe_battle_bay_local_sides_button@,
  FN_OPEN = @crc:victoryroaddeluxe_battle_bay_local_sides_open@ --[[RS / B on the grid (Menus/battle_bay_local_sides.toml)]],
  MENU = @crc:enjoy_team_select_menu@,
  GRID = @crc:vs01_43_enjoy_team_select_emblem_icon@,
  SETTINGS_BUTTON = @crc:vs01_49_soccer_game_option_list_button@,
  SETTINGS_WINDOW = @crc:win05_43_soccer_game_option_list_base@, -- the free match's
  CURSOR = @crc:cursor@, FOCUS_ANIME = @crc:Focus@, FOCUS_STYLE = @crc:button@,
  PRIORITY = 845, -- the retail settings button's
  SE_REFUSED = @crc:sy0003@,
  RULE_FREE = "versus", -- the free match's rule of sides (VRFW's options.toml [config.local_multiplayer.rules])
  LABEL_TEXT = "VictoryRoadDeluxe.battle_bay_local_sides",
  KEY_TEXT = "<CMD_VICTORYROADDELUXE_BATTLE_BAY_MODE_SWITCH>",
  LABELS = { @crc:_text_list01_on@, @crc:_text_list01_off@ },
  KEYS = { @crc:_text_btn01_on@, @crc:_text_btn01_off@ },
  PLACE_FRAMES = 30, -- frames after its opening the button follows the settings button into place
  PICK_QUIET_FRAMES = 10, -- frames after a custom team pick the key opens nothing: its press was the pick's accept
  on = true, -- the settings button is shown (battle_bay_run_settings_button)
  picking = false, -- the custom team pick is up
  place = 0, quiet = 0,
  teams = {}, -- the team each panel names: [true] = the player's (left), [false] = the rival's (right)
  co = nil, -- the open screen's coroutine
}

function VictoryRoadDeluxe.battle_bay_local_sides_log(...)
  VictoryRoadDeluxe.battle_bay_logger(VictoryRoadDeluxe.battle_bay_local_sides, "VictoryRoadDeluxe.battle_bay_local_sides")(...)
end

-- Shows or hides the button with the settings button (`on`).
function VictoryRoadDeluxe.battle_bay_local_sides_button(on)
  local M = VictoryRoadDeluxe.battle_bay_local_sides
  M.on = on
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, M.BUTTON, 0, on and not M.picking)
end

-- Whether people can play together on this PC (options.toml [config.battle_bay_local_sides] available). While they
-- cannot, the button is greyed and both it and its key only give the refused sound.
function VictoryRoadDeluxe.battle_bay_local_sides_available()
  return VRFW.host.config("VictoryRoadDeluxe", "battle_bay_local_sides.available", "boolean")
end

-- The button's scale and distance from the settings button under the header in use: BasicQOL's compact one or the game's.
function VictoryRoadDeluxe.battle_bay_local_sides_place()
  if VRFW.host.config_optional("BasicQOL", "header_shift.dy", "number") ~= nil then
    return VRFW.host.config("VictoryRoadDeluxe", "battle_bay_local_sides.compact_scale", "number"),
      VRFW.host.config("VictoryRoadDeluxe", "battle_bay_local_sides.compact_dx", "number")
  end
  return VRFW.host.config("VictoryRoadDeluxe", "battle_bay_local_sides.retail_scale", "number"),
    VRFW.host.config("VictoryRoadDeluxe", "battle_bay_local_sides.retail_dx", "number")
end

-- The grid's tiles and the two top bar buttons take clicks or not.
function VictoryRoadDeluxe.battle_bay_local_sides_grid_clicks(on)
  local M = VictoryRoadDeluxe.battle_bay_local_sides
  for i = 0, (funcLuaMenuCommand(@crc:CMND_GET_CREATE_LAYER_NUM@, M.GRID) or 0) - 1 do
    funcLuaMenuCommand(@crc:CMND_END_BLY_DETAIL_TITLE@ --[[click zone]], M.GRID, i, on)
  end
  for _, button in ipairs({ M.SETTINGS_BUTTON, M.BUTTON }) do
    funcLuaMenuCommand(@crc:CMND_END_BLY_DETAIL_TITLE@ --[[click zone]], button, 0, on)
  end
end

-- Whether nothing is up over the grid: the settings, the Draft; on the Campaign grid the squad viewer and a run start too.
function VictoryRoadDeluxe.battle_bay_local_sides_free()
  if VictoryRoadDeluxe.battle_bay_draft_free() then
    return VictoryRoadDeluxe.battle_bay_draft.mode == nil
      and VRFW.host.layers.open(VictoryRoadDeluxe.battle_bay_local_sides.SETTINGS_WINDOW, 0) ~= true
  end
  local hold = VictoryRoadDeluxe.battle_bay_run_settings.hold
  return VictoryRoadDeluxe.battle_bay_run_settings_free() and (hold == nil or hold:over())
end

-- The button's texts, priority and look as the settings button's.
function VictoryRoadDeluxe.battle_bay_local_sides_draw(i)
  local M = VictoryRoadDeluxe.battle_bay_local_sides
  funcLuaMenuCommand(@crc:CMND_SET_DRAW_PRIORITY@, M.BUTTON, i, M.PRIORITY, true)
  local scale = VictoryRoadDeluxe.battle_bay_local_sides_place()
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_SCALE@, M.BUTTON, scale, scale, 1, i)
  local label = VRFW.host.text(M.LABEL_TEXT)
  if not VictoryRoadDeluxe.battle_bay_local_sides_available() then
    label = "[CGRAYOUT04]" .. label .. "[C]"
  end
  for _, node in ipairs(M.LABELS) do
    funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, M.BUTTON, node, label, i)
  end
  for _, node in ipairs(M.KEYS) do
    funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, M.BUTTON, node, M.KEY_TEXT, i)
  end
  funcLuaMenuCommand(@crc:CMND_PLAY_ANIME_TYPE@, M.BUTTON, i, M.FOCUS_ANIME, 2, M.FOCUS_STYLE)
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, M.BUTTON, i, M.CURSOR, false)
  M.place = M.PLACE_FRAMES
end

-- Puts the two buttons, as a pair, in the middle of the header: the settings button half their distance left of its own
-- place, which is the header's middle, the other one that distance right of it. An attached layer moves in its joint's px,
-- which the header scales. The header and the copy are both centred, so the engine keeps the pair in the middle of a wider
-- screen (docs/framework/screen-space.md).
function VictoryRoadDeluxe.battle_bay_local_sides_follow()
  local M = VictoryRoadDeluxe.battle_bay_local_sides
  local scale, dx = VictoryRoadDeluxe.battle_bay_local_sides_place()
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_POS@, M.SETTINGS_BUTTON, -dx / 2 / scale, 0, 0, 0)
  local x, y = funcLuaMenuCommand(VRFW.commands.LAYER_GLOBAL_POSITION, M.SETTINGS_BUTTON, 0)
  if type(x) == "number" and type(y) == "number" then
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_POS@, M.BUTTON, x + dx, y, 0, 0)
  end
end

-- The grid names its rule of sides, whose own choice the screen shows and the next match uses. Asked on each decision
-- (no match starts without one) and when the screen opens, never at OnInit: the menu loads the Campaign's and the free
-- match's script together, and only the one in use gets the decisions and the keys.
function VictoryRoadDeluxe.battle_bay_local_sides_name_rule()
  VRFW.side_select.use_rule(VictoryRoadDeluxe.battle_bay_draft_free() and VictoryRoadDeluxe.battle_bay_local_sides.RULE_FREE
    or VictoryRoadDeluxe.battle_bay_run_match_ids.LOCAL_SIDES)
end

-- The name and crest of the team a panel names, as the side screen takes them; nil while the panel names none.
function VictoryRoadDeluxe.battle_bay_local_sides_team(left)
  local team = VictoryRoadDeluxe.battle_bay_local_sides.teams[left]
  if type(team) ~= "number" or team == 0 then
    return nil
  end
  if VictoryRoadDeluxe.battle_bay_active_team_draws_tile(team) then
    local d = VictoryRoadDeluxe.battle_bay_active_team_tile(team)
    if d ~= nil and d.name ~= "" then
      return { name = d.name, emblem = d.emblem }
    end
  end
  local look = VRFW.team.look(team)
  if look ~= nil then
    return look
  end
  local has, crest = VRFW.host.command(VRFW.team.TEAM_INFO, team, 6 --[[the crest]], 0)
  return { name = VRFW.team.name(team), emblem = has and crest or nil }
end

-- The open screen: the grid and the settings button take no click meanwhile.
function VictoryRoadDeluxe.battle_bay_local_sides_show()
  VictoryRoadDeluxe.battle_bay_local_sides_name_rule()
  local M = VictoryRoadDeluxe.battle_bay_local_sides
  VictoryRoadDeluxe.battle_bay_local_sides_grid_clicks(false)
  local ok, kept = pcall(VRFW.side_select.open, M.MENU, { yours = VictoryRoadDeluxe.battle_bay_local_sides_team(true),
    rival = VictoryRoadDeluxe.battle_bay_local_sides_team(false) })
  VictoryRoadDeluxe.battle_bay_local_sides_grid_clicks(true)
  if not ok then
    error(kept, 0)
  end
  if kept == nil then
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, M.SE_REFUSED)
  end
  VictoryRoadDeluxe.battle_bay_local_sides_log("side screen closed (" .. tostring(kept) .. ")")
end

-- Runs the open screen's coroutine one step.
function VictoryRoadDeluxe.battle_bay_local_sides_resume()
  local M = VictoryRoadDeluxe.battle_bay_local_sides
  local ok, err = coroutine.resume(M.co)
  if not ok then
    VictoryRoadDeluxe.battle_bay_local_sides_log("screen error", tostring(err))
  end
  if not ok or coroutine.status(M.co) == "dead" then
    M.co = nil
  end
end

-- Opens the side screen: not over the settings, the Draft, the squad viewer, a run start or its hold, the custom pick or
-- another window.
function VictoryRoadDeluxe.battle_bay_local_sides_open()
  local M = VictoryRoadDeluxe.battle_bay_local_sides
  if M.co ~= nil or M.picking or M.quiet > 0 or not M.on or not VictoryRoadDeluxe.battle_bay_local_sides_free()
    or VRFW.menu.busy() then
    return
  end
  if not VictoryRoadDeluxe.battle_bay_local_sides_available() then
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, M.SE_REFUSED)
    return
  end
  M.co = coroutine.create(VictoryRoadDeluxe.battle_bay_local_sides_show)
  VictoryRoadDeluxe.battle_bay_local_sides_resume()
end

-- Follows the custom team pick: the button leaves while it is up, the key rests a moment after it.
function VictoryRoadDeluxe.battle_bay_local_sides_pick_step()
  local M, grid = VictoryRoadDeluxe.battle_bay_local_sides, VictoryRoadDeluxe.battle_bay_tournament_grid
  local picking = type(grid) == "table" and grid.pick ~= nil
  if picking ~= M.picking then
    M.picking = picking
    M.quiet = M.PICK_QUIET_FRAMES
    VictoryRoadDeluxe.battle_bay_local_sides_button(M.on)
  elseif M.quiet > 0 then
    M.quiet = M.quiet - 1
  end
end

do
  local OWNER = "VictoryRoadDeluxe.battle_bay_draft_local_sides"

  -- The free match's settings window takes the clicks of the grid and of its own button; this one's go with them.
  if VictoryRoadDeluxe.battle_bay_draft_free() then
    local function button_clicks(on)
      return { after = function()
        funcLuaMenuCommand(@crc:CMND_END_BLY_DETAIL_TITLE@ --[[click zone]], VictoryRoadDeluxe.battle_bay_local_sides.BUTTON, 0, on)
      end }
    end
    Wrap(OWNER, "OpenSoccerGameOptionList", button_clicks(false))
    Wrap(OWNER, "CloseSoccerGameOptionList", button_clicks(true))
  end

  -- A click on the button opens the screen; nothing is decided on the grid while it is up.
  Wrap(OWNER, "OnDecideFocus", { around = function(decide, a1, a2, ...)
    local M = VictoryRoadDeluxe.battle_bay_local_sides
    if M.co ~= nil then
      return
    end
    if a1 == M.BUTTON then
      VictoryRoadDeluxe.battle_bay_local_sides_open()
      return
    end
    VictoryRoadDeluxe.battle_bay_local_sides_name_rule()
    return decide(a1, a2, ...)
  end })

  -- The panels name the teams the side screen shows.
  Wrap(OWNER, "UpdateTeamNameText", { after = function(a1, a2)
    VictoryRoadDeluxe.battle_bay_local_sides.teams[a2 and true or false] = a1
  end })

  Wrap(OWNER, "OnFunction", { around = function(fn, a1, a2, ...)
    local M = VictoryRoadDeluxe.battle_bay_local_sides
    if M.co ~= nil then
      return 1
    end
    if a1 == M.FN_OPEN then
      VictoryRoadDeluxe.battle_bay_local_sides_open()
      return 1
    end
    return fn(a1, a2, ...)
  end })

  Wrap(OWNER, "OnOpenLayer", { after = function(a1, a2)
    if a1 == VictoryRoadDeluxe.battle_bay_local_sides.BUTTON then
      VictoryRoadDeluxe.battle_bay_local_sides_draw(a2 or 0)
    end
  end })

  -- frame-calls: the button's place for PLACE_FRAMES frames after its opening, the screen's coroutine while it is up;
  -- idle frames only compare the custom pick's state
  Wrap(OWNER, "Step", { after = function()
    local M = VictoryRoadDeluxe.battle_bay_local_sides
    VictoryRoadDeluxe.battle_bay_local_sides_pick_step()
    if M.place > 0 then
      M.place = M.place - 1
      VictoryRoadDeluxe.battle_bay_local_sides_follow()
    end
    if M.co ~= nil then
      VictoryRoadDeluxe.battle_bay_local_sides_resume()
    end
  end })
end
