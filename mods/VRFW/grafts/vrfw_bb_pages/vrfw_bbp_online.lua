--@lib vrfw_block_helpers.lua#Wrap
VRFW.battle_bay_pages_online = {
  OWNER = "VRFW.battle_bay_pages_online",
  RETAIL = @crc:CMND_VRFW_BB_PAGE_RETAIL@,
  NAME = @crc:CMND_VRFW_BB_ONLINE_NAME@,
  PEER = @crc:CMND_VRFW_BB_ONLINE_PEER@,
  -- the game's team info query (team, 2) -> found, the team's name
  TEAM_INFO = 2151743654,
  -- the team name text of each panel side (true = left)
  NAME_LAYER = {[true] = 2945114490 --[[vs01_44_p1_enjoy_team_select_teamInfo]], [false] = 2708277675 --[[vs01_45_p1_enjoy_team_select_teamInfo]]},
  NAME_TEXT = {[true] = 3778687894 --[[_text_team_name01]], [false] = 2016633388 --[[_text_team_name02]]},
  SLOT = @crc:CMND_VRFW_BB_PAGE_SLOT@,
  GRID = @crc:vs01_43_enjoy_team_select_emblem_icon@ --[[vs01_43_enjoy_team_select_emblem_icon]],
  LOCK = @crc:mainmenu90_30_lock_icon@ --[[mainmenu90_30_lock_icon]],
  -- This grid has the page keys and the category strip (vrfw_bbp_grid.lua, bb_pages.toml): with both players' mods
  -- matching it offers every team (docs/framework/bb-pages.md §7.1).
  PAGES_UI = true,
  -- The handshake outcome feed (online.md §5): a grid opened on the game's own list while the handshake was pending
  -- is built again with every team when the outcome turns «match» (bb-pages.md §7.1).
  OUTCOME_FEED = "VRFW.feed:VRFW.native_online",
  OUTCOME_MATCH = 2,
  -- true while the grid shows the game's own list
  retail_shown = false,
}

function VRFW.battle_bay_pages_online.log(...)
  VRFW.battle_bay_pages_online.logger = VRFW.battle_bay_pages_online.logger or VRFW.logger.new("VRFW bb_pages")
  VRFW.battle_bay_pages_online.logger(...)
end

function VRFW.battle_bay_pages_online_retail(why)
  local O = VRFW.battle_bay_pages_online
  local rows = VRFW.host.command(O.RETAIL, O.PAGES_UI and 1 or 0)
  -- the slots already created get their emblems again (the rest are set up by the game from the rebuilt records)
  local n = funcLuaMenuCommand(@crc:CMND_GET_CREATE_LAYER_NUM@, O.GRID) or 0
  -- Rows 0 = the extended list: the team select is offline (this script also runs for the offline grid), or online with
  -- matching mods and page keys (every team, each decide sent as a pick).
  O.retail_shown = type(rows) == "number" and rows > 0
  if O.retail_shown and SetupEmblemIcon ~= nil then
    for i = 0, n - 1 do
      local team, unlocked, check, lock = funcLuaCommand(O.SLOT, i)
      if type(team) == "number" and team ~= 0 then
        pcall(SetupEmblemIcon, i, team, unlocked == true, check == true)
      end
      -- The rows of the "win it to unlock it" rule are open online.
      if type(lock) == "number" and lock >= 0 and unlocked == true then
        VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, O.LOCK, lock, false)
      elseif type(lock) == "number" and lock >= 0 then
        -- A locked slot's padlock gets the closed look.
        VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, O.LOCK, 868450029 --[[_lock_icon01_off]], true, lock)
        VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, O.LOCK, 3251826719 --[[_lock_icon01_on]], false, lock)
        VRFW.host.menu_command(@crc:CMND_PLAY_ANIME_TYPE@, O.LOCK, lock, 1286797620 --[[Active]], 2, 2274335502 --[[lock]])
      end
    end
  end
  VRFW.battle_bay_pages_online.log(string.format("network variant %s: retail rows %s (0 = the extended list), slots %d", why, tostring(rows), n))
end

-- The handshake matched while the grid shows the game's own list: the run time builds the grid again with every team
-- on the page of the team under the cursor; the page keys and the category strip (vrfw_bbp_grid.lua) read it again.
function VRFW.battle_bay_pages_online.reload(outcome)
  local O = VRFW.battle_bay_pages_online
  if not O.retail_shown or outcome ~= O.OUTCOME_MATCH then
    return
  end
  local keep = 0
  local cursor = funcLuaMenuCommand(VRFW.commands.FOCUS_INDEX, O.GRID)
  if type(cursor) == "number" then
    local team = funcLuaCommand(O.SLOT, cursor)
    keep = type(team) == "number" and team or 0
  end
  local rows, slot = VRFW.host.command(O.RETAIL, O.PAGES_UI and 1 or 0, keep)
  if rows ~= 0 then
    O.log(string.format("network variant: the handshake matched, the grid stays on the game's own list (answer %s)", tostring(rows)))
    return
  end
  O.retail_shown = false
  local B = VRFW.battle_bay_pages
  if type(B) ~= "table" or type(B.query) ~= "function" then
    return
  end
  B.query()
  B.load_info()
  B.cat_cursor = {}
  B.preload(string.format("online reload s%d c%d p%d", B.season, B.cat, B.page))
  if type(slot) == "number" and slot >= 0 then
    local n = funcLuaMenuCommand(@crc:CMND_GET_CREATE_LAYER_NUM@, O.GRID) or 0
    funcLuaMenuCommand(VRFW.commands.FOCUS_SET, O.GRID, slot, true)
    funcLuaMenuCommand(@crc:CMND_SET_CURSOR_LOCATOR@, O.GRID, 3313461902 --[[cursor]], slot, n)
  end
  B.draw()
  O.log(string.format("network variant reload: every team, category %d/%d page %d/%d, cursor team 0x%08X slot %s",
    B.cat, B.cats, B.page, B.pages, keep % 4294967296, tostring(slot)))
end

do
  local init = OnInit
  function OnInit(...)
    local r = table.pack(init(...))
    local ok, err = pcall(VRFW.battle_bay_pages_online_retail, "open")
    if not ok then
      VRFW.battle_bay_pages_online.log("online error " .. tostring(err))
    end
    local O = VRFW.battle_bay_pages_online
    local heard, why = VRFW.menu_event.on(O.OUTCOME_FEED, 0, O.OWNER .. ".outcome", function(outcome)
      local rok, rerr = pcall(O.reload, outcome)
      if not rok then
        O.log("online reload error " .. tostring(rerr))
      end
    end)
    if not heard and why ~= VRFW.menu_event.LATER then
      O.log("the handshake outcome feed does not reach this grid: it stays on the list it opened with (" .. tostring(why) .. ")")
    end
    return table.unpack(r, 1, r.n)
  end
  if type(VRFW) == "table" and type(VRFW.host) == "table" then VRFW.host.record_wrapper(OnInit, init) end
end

-- With every team on (both players' mods match, bb-pages.md §7.1) the panel of the other player's side shows the team
-- the other player picked: the pick was written into the peer slot team, so the game's own panel code draws its crest,
-- formation, members and tactics from it, and the name is the one the picker's grid showed. The own side's names are
-- told to the run time, so a pick carries the name this grid shows (a Personal Teams tile's name lives on one PC only).
-- Globals only; nothing runs at chunk load but the wraps.

-- The panel side `left`'s team on an online grid with every team: the peer slot team and the picker's name, or nil
-- (the game's team; also while the other player's pick has not arrived: the grid's Update draws that side again when
-- it does, bb-pages.md §7.1).
function VRFW.battle_bay_pages_online.peer(left)
  local O = VRFW.battle_bay_pages_online
  local ok, team, name = VRFW.host.try_command(O.PEER, left == true and 1 or 0)
  if not ok or type(team) ~= "number" then
    return nil
  end
  if team == 0 then
    return nil
  end
  return team, name or ""
end

do
  local O = VRFW.battle_bay_pages_online

  -- the panel's crest, formation and tactics: the peer slot team on the other player's side
  for _, fname in ipairs({"UpdateBackgroundIcon", "UpdateFormation", "UpdateTacticsLayer"}) do
    Wrap(O.OWNER, fname, {around = function(previous, team, left, ...)
      local peer = O.peer(left)
      return previous(peer or team, left, ...)
    end})
  end

  Wrap(O.OWNER, "UpdateTeamNameText", {around = function(previous, team, left, ...)
    local peer, name = O.peer(left)
    local r = table.pack(previous(peer or team, left, ...))
    if peer ~= nil and type(name) == "string" and name ~= "" then
      funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, O.NAME_LAYER[left == true], O.NAME_TEXT[left == true], name)
    elseif peer == nil and type(team) == "number" and team ~= 0 then
      -- this grid's own name of the team: a pick of it carries the name (only answered with every team on)
      local found, shown = funcLuaCommand(O.TEAM_INFO, team, 2)
      if found and type(shown) == "string" then
        VRFW.host.command(O.NAME, team, shown)
      end
    end
    return table.unpack(r, 1, r.n)
  end})
end
