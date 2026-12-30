-- The tactics page of the formation screens (the «T» button: the Effect panel, the geoglyph and the tactics' bars) shows
-- the fourth tactic too (docs/framework/fourth-tactic.md). The page draws and walks every bar its menu declares, so
-- Features/Docks/Menus/tactic_rows.toml declares four and parks the fourth off the screen: without the fourth tactic the
-- page is the game's. With it this file sets the third bar under the second and brings the fourth in, one step lower.
-- An include's patch runs before VRFW.commands and the lazy libraries exist: they are read when a function runs.
VRFW.tactic_page_wraps = VRFW.tactic_page_wraps or {}
local W = VRFW.tactic_page_wraps

local OWNER = "VRFW.tactic_page"
local MATCH_SCREEN = "soccer_formation_menu"   -- the formation screen of a match; the others show a team outside one
local FOURTH, RETAIL_BARS, BARS = 3, 3, 4
local FIELD_TACTIC = 9                         -- the tactic field of GET_TEAM_SET_INFO and TEAM_INFO
local AXIS_X = 0

-- viewed_team: the team id of a page that shows another team (the opponents' squads), 0 = a team set.
-- set, kind: the team set the page showed last.
local S = { viewed_team = 0, set = nil, kind = nil }

local K = nil
local function names()
  K = K or {
    BASE = VRFW.crc32("soccer11_18_tactics_info_base"),
    FOCUS = VRFW.crc32("team03_04_p1_tactics_focus"),
    THIRD_PLACE = VRFW.crc32("_atc_tactics03"),
    FOURTH_PLACE = VRFW.crc32("_atc_tactics04"),
  }
  return K
end

local function wrap(name, make)
  local orig = _G[name]
  if type(orig) ~= "function" or orig == W[name] then return end
  W[name] = make(orig)
  _G[name] = W[name]
end

--- The tactic a query answers for a slot, 0 = none.
local function tactic_of(has, tactic)
  return has == true and type(tactic) == "number" and tactic or 0
end

--- Whether the page has the fourth bar: in a match when the match plays four, else while a mod asks for the fourth
--- tactic; a team that is not the player's only when it carries one.
local function four_bars()
  local C = VRFW.commands
  local plays, usable = VRFW.host.command(C.VRFW_FOURTH_TACTIC)
  if VRFW.host.script() == MATCH_SCREEN then
    return plays == true
  end
  if usable ~= true then
    return false
  end
  if S.viewed_team ~= 0 then
    return tactic_of(VRFW.host.command(C.TEAM_INFO, S.viewed_team, FIELD_TACTIC, FOURTH)) ~= 0
  end
  local editor = VRFW.team_editor
  if S.set ~= nil and type(editor) == "table" and editor.foreign() ~= nil then
    return tactic_of(VRFW.host.command(C.GET_TEAM_SET_INFO, S.set, S.kind, FIELD_TACTIC, FOURTH)) ~= 0
  end
  return true
end

--- The places of the third and the fourth bar (options.toml [config.tactic_page], { three bars, four bars }).
local function place(four)
  local at = four and 2 or 1
  VRFW.paint.on(names().BASE, 0, OWNER, function(layer, instance)
    for node, key in pairs({ [K.THIRD_PLACE] = "third_x", [K.FOURTH_PLACE] = "fourth_x" }) do
      local x = select(at, VRFW.host.config("VRFW", "tactic_page." .. key, "number"))
      VRFW.host.menu_command(VRFW.commands.NODE_POSITION, layer, instance, node, AXIS_X, x)
    end
  end)
end

wrap("ChangeShowTacticsDetailInfo", function(orig)
  return function(show, ...)
    if not show then
      return orig(show, ...)
    end
    local four = four_bars()
    place(four)
    S.set, S.kind = nil, nil
    orig(show, ...)
    -- the draw named the team set it shows: only now is another player's set known
    if four and not four_bars() then
      four = false
      place(four)
    end
    VRFW.host.menu_command(VRFW.commands.FOCUS_COUNT, names().FOCUS, four and BARS or RETAIL_BARS)
    if four and S.viewed_team ~= 0 then
      -- the game's draw of the bars reads a team set also while the page shows another team
      for slot = 0, FOURTH do
        SetupTacticsLayer(slot, tactic_of(VRFW.host.command(VRFW.commands.TEAM_INFO, S.viewed_team, FIELD_TACTIC, slot)))
      end
    end
  end
end)

wrap("ChangeShowTacticsInfo", function(orig)
  return function(show, slot, set, kind, ...)
    if show then
      S.set, S.kind = set, kind
    end
    return orig(show, slot, set, kind, ...)
  end
end)

wrap("SetTeamId", function(orig)
  return function(team, ...)
    S.viewed_team = type(team) == "number" and team or 0
    return orig(team, ...)
  end
end)
