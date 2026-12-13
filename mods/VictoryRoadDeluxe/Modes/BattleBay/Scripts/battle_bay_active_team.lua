-- vrfw: budget = 5000000, memory_kb = 65536, allow = ["save"], after = "battle_bay_campaign_trophy.lua"
-- The Active team and Personal Teams tiles: their team mirrored onto the tile, their match request and level sync
-- Victory Road Deluxe, Battle Bay part: the Active team and Personal Teams tiles of the Estadio BB grid. The Active team tile
-- plays the player's active team as it is (the team the game uses outside the Battle Bay); each Personal Teams tile plays one
-- of the player's team docks, or a saved team template when a mod offers them (VRFW.team_templates). The menu graft
-- victoryroaddeluxe_battle_bay_active_team mirrors the team onto the tile's member rows through these commands; the match
-- request of a tile is turned into the player's own team set by the native answers of Features\battle_bay_active_team.toml.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}

local Grid = require "lib/battle_bay/grid"
local Block = require "lib/battle_bay/campaign_block"
local Rows = require "lib/battle_bay/member_rows"
local Tiles = require "lib/battle_bay/tiles"

local info, warn = VRFW.logger("VictoryRoadDeluxe.BattleBayActiveTeam")

-- The native answer tables of Features\battle_bay_active_team.toml.
local TILE_TABLE = "VictoryRoadDeluxe.BattleBayActiveTeam"
local SET_TABLE = "VictoryRoadDeluxe.BattleBayActiveSet"
local NAME_TABLE = "VictoryRoadDeluxe.BattleBayTeamName"
local REQUEST_MARK_KEY = "VictoryRoadDeluxe.battle_bay_active_team.request_mark"
local REQUEST_TILE_KEY = "VictoryRoadDeluxe.battle_bay_active_team.request_tile"
-- The save document that keeps the template each picked Personal Teams tile plays ("team:template,...", read as
-- team -> template).
local RUN_DOCUMENT = "battle_bay_personal_run"
local RUN_STORE = VRFW.save.doc.new(RUN_DOCUMENT, {
  text = true, aside = false, log = "VictoryRoadDeluxe.BattleBayPersonalRun",
  default = function() return {} end,
  decode = function(text)
    local map = {}
    for team, template in text:gmatch("(%d+):(%d+)") do
      map[tonumber(team)] = tonumber(template)
    end
    return map
  end,
  encode = function(map)
    local parts = {}
    for tile, kept in pairs(map) do
      parts[#parts + 1] = string.format("%.0f:%d", tile, kept)
    end
    table.sort(parts)
    return table.concat(parts, ",")
  end,
})
-- The team sets the game holds: a set number runs from 0 to this count - 1.
local TEAM_SETS = VRFW.game.field("Party.TeamSetCount")
-- The bytes of a match team name block (its last byte ends the text).
local NAME_BYTES = VRFW.game.field("TeamInfo.NameBytes")
-- The play mode of the story and the party block's VS team set of each play mode.
local STORY_PLAY_MODE = VRFW.game.field("Game.PlayModeStory")
local PARTY_VS_SET_STORY = VRFW.game.field("Party.StoryTeamSet")
local PARTY_VS_SET = VRFW.game.field("Party.ActiveTeamSet")
local SESSION_PLAY_MODE = VRFW.game.field("Game.PlayMode")
local REQUEST_GAME = VRFW.game.field("Match.StartRequestInfo") + VRFW.game.field("MatchInfo.Game")
local REQUEST_DIFFICULTY = VRFW.game.field("Match.StartRequestInfo") + VRFW.game.field("MatchInfo.Difficulty")

-- Whether the tiles' native tables are written (once, on the first use).
local set_up = false
-- The Active team tile's team id (0 = off) and the Personal Teams tiles: team id -> the team set it plays (Tiles.NO_DOCK = none yet).
local ACTIVE = 0
local DOCK_OF = {}
-- "team:dock" of every Personal Teams tile, sorted (CMND_..._PERSONAL_DOCKS).
local DOCK_LIST = {}
-- The last seen state of a Personal Teams tile's team: true = 11 starters, false = not, nil = not read yet.
local DOCK_READY = {}
-- The native blocks of the request mark and of the request's tile.
local request_mark, request_tile = nil, nil

-- `team` plays team set `set`: the match request answers' table, and the framework (an online Estadio BB pick of the
-- tile then carries the game's snapshot of that set, docs/framework/bb-pages.md §7.1) -> true when the table took it.
local function set_tile_set(team, set)
  if not pcall(VRFW.native.table_set, SET_TABLE, team, set) then
    return false
  end
  if VRFW.native.battle_bay_team_set ~= nil then
    pcall(VRFW.native.battle_bay_team_set, team, set)
  end
  return true
end

-- Writes the tile tables of the native answers; a tile whose tables are not written plays its placeholders and is refused.
-- Run by a job after the first slot load (TILES_JOB), or at once by the first use that comes before it ends.
local function write_tiles()
  if set_up then
    return
  end
  set_up = true
  local active = Tiles.resolve(Tiles.active_id())
  if active.team == 0 then
    warn("off (" .. tostring(active.why) .. "): the Active team tile plays its placeholder players")
    return
  end
  if not VRFW.is_on("BattleBayActiveTeamRequest") then
    warn("the hook BattleBayActiveTeamRequest is off: the tile would play its placeholder players, so it is refused")
    return
  end
  if not pcall(VRFW.native.table_set, TILE_TABLE, active.team, 1) then
    warn("the hook's table not written: the tile is refused")
    return
  end
  ACTIVE = active.team
  info(string.format("tile %s = %s (%s): its matches play the player's active team", Tiles.active_id(), active.key,
    VRFW.ids.hex_text(ACTIVE)))
  for _, tile in ipairs(Tiles.personal()) do
    local team = Tiles.resolve(tile.id).team
    -- a tile with no team dock gets its team set only when one of its templates is picked (BattleBayTilePlays)
    if team ~= 0 and pcall(VRFW.native.table_set, TILE_TABLE, team, 1)
      and (tile.dock == Tiles.NO_DOCK or set_tile_set(team, tile.dock)) then
      DOCK_OF[team] = tile.dock
      DOCK_LIST[#DOCK_LIST + 1] = string.format("%.0f:%d", team, tile.dock)
    else
      warn("Personal Teams tile " .. tile.id .. " is off: its team or the hook's tables")
    end
    VRFW.job.step()
  end
  table.sort(DOCK_LIST)
  local mark = VRFW.memory.buffer("battle_bay_active_request_mark", 8)
  if type(mark) == "number" and pcall(VRFW.state.set, REQUEST_MARK_KEY, mark) then
    request_mark = mark
  else
    warn("the request mark is not set up: the team set applies only to a request the native answer did not turn")
  end
  local tile_block = VRFW.memory.buffer("battle_bay_active_request_tile", 8)
  if type(tile_block) == "number" and pcall(VRFW.state.set, REQUEST_TILE_KEY, tile_block) then
    request_tile = tile_block
  else
    warn("the request's tile is not recorded: a Personal Teams tile turned by the native answer plays the active team set")
  end
end

-- The tiles' teams read the team catalogue (the team_rosters prebuilt and the team table): until 2026-12-11 the first
-- Battle Bay screen paid it in its frame (BattleBayPersonalDocks 48.1 ms: decode 18.9, team table 14.7, owner log
-- 21:44:27). A job writes the tiles over the frames after the first slot load; its table reads wait on a worker thread.
local TILES_JOB = "battle bay tiles"
local function set_up_tiles()
  -- a job between two tiles has set_up already: its rest runs now
  if VRFW.job.running(TILES_JOB) then VRFW.job.finish(TILES_JOB) end
  write_tiles()
end
VRFW.on("save:slot_load", function()
  if not set_up and not VRFW.job.running(TILES_JOB) then VRFW.job.start(TILES_JOB, write_tiles) end
  return nil
end)

-- True for the Active team tile and every Personal Teams tile.
local function is_tile(team)
  set_up_tiles()
  return team ~= 0 and (team == ACTIVE or DOCK_OF[team] ~= nil)
end

-- CMND_VICTORYROADDELUXE_BATTLE_BAY_PERSONAL_DOCKS -> "team:dock,..." of the Personal Teams tiles, the Active team tile's team
function VictoryRoadDeluxe.BattleBayPersonalDocks()
  set_up_tiles()
  return table.concat(DOCK_LIST, ","), ACTIVE
end

-- CMND_VICTORYROADDELUXE_BATTLE_BAY_PERSONAL_DOCK_READY (team, 1 = 11 starters) -> ok
function VictoryRoadDeluxe.BattleBayPersonalDockReady(team, ready)
  set_up_tiles()
  team = VRFW.ids.unsigned(tonumber(team) or 0) or 0
  if DOCK_OF[team] == nil then
    return false
  end
  DOCK_READY[team] = (tonumber(ready) or 0) ~= 0
  return true
end

-- "position:param,…" -> { [position] = param }
local function parse_lineup(text)
  local out = {}
  for position, param in string.gmatch(tostring(text or ""), "(%d+):(%d+)") do
    local place, id = tonumber(position), VRFW.ids.unsigned(tonumber(param))
    if place and id and id ~= 0 then
      out[place] = id
    end
  end
  return out
end

-- The row leader of a mirrored line-up: the captain, else place 0, else the first place; and why.
local function leader_of(final, captain)
  local first
  for slot, id in pairs(final) do
    if captain ~= 0 and id == captain then
      return id, "captain"
    end
    if first == nil or slot < first then
      first = slot
    end
  end
  if final[0] then
    return final[0], "place 0"
  end
  return first and final[first], "first place"
end

-- The active VS team set last mirrored (the request's fallback when the party block is not readable).
local mirrored_set = nil
-- Each tile's own placeholder of its member places (team -> slot -> chara_param), as first seen this session.
local PLACEHOLDER = {}
-- Team -> the name last written as its match name.
local name_written = {}
local DRAFT_UNCHANGED = "Draft crest and kit unchanged, Draft name unchanged"

-- The crest and kit of `team`'s team record (0 = left as it is) -> note.
local function write_look(team, label, emblem, uniform)
  if emblem == 0 and uniform == 0 then
    return "no emblem / kit to write"
  end
  local record, why = VRFW.teams.config.find(team)
  local view = record and VRFW.memory.struct("TeamRecord", record)
  if not view then
    warn("mirror: the " .. label .. "'s team record not read: " .. tostring(why or "struct off"))
    return label .. " team record not read"
  end
  local done = {}
  for _, field in ipairs({ { "Emblem", emblem }, { "Uniform", uniform } }) do
    local name, value = field[1], field[2]
    if value ~= 0 and view[name] ~= value then
      if pcall(function() view[name] = value end) then
        done[#done + 1] = name .. " " .. VRFW.ids.hex_text(value)
      else
        warn("mirror: the " .. label .. "'s " .. name .. " NOT written")
      end
    end
  end
  if #done == 0 then
    return label .. " crest and kit unchanged"
  end
  return label .. " " .. table.concat(done, ", ")
end

-- `text` cut to at most `max` bytes without splitting a UTF-8 character.
local function utf8_cut(text, max)
  if #text <= max then
    return text
  end
  local length = max
  while length > 0 do
    local byte = text:byte(length + 1)
    if byte == nil or byte < 0x80 or byte >= 0xC0 then
      break
    end
    length = length - 1
  end
  return text:sub(1, length)
end

-- `name` as the match name of `team`, kept in the native block `block_name` -> note.
local function write_name(team, name, block_name)
  if type(name) ~= "string" or name == "" then
    return "no team name to write"
  end
  if not VRFW.is_on("BattleBayTeamLook") then
    return "name: the hook BattleBayTeamLook is off"
  end
  name = utf8_cut(name, NAME_BYTES - 1)
  if name_written[team] == name then
    return "name unchanged"
  end
  local block = VRFW.memory.buffer(block_name, NAME_BYTES)
  if type(block) ~= "number" or block == 0 then
    warn("mirror: no native block for the team name")
    return "name NOT written"
  end
  local bytes = { name:byte(1, -1) }
  bytes[#bytes + 1] = 0
  if not VRFW.memory.write_array("u8", block, bytes) then
    warn("mirror: the team name NOT written")
    return "name NOT written"
  end
  if not pcall(VRFW.native.table_set, NAME_TABLE, team, block) then
    warn("mirror: the team name table NOT written")
    return "name NOT written"
  end
  name_written[team] = name
  return "name «" .. name .. "»"
end

-- The active team's kit and name onto the Draft team -> note.
local function write_draft_identity(uniform, name)
  local draft = Tiles.draft_team()
  if draft == 0 then
    return "no Draft team"
  end
  return write_look(draft, "Draft", 0, uniform) .. ", Draft " .. write_name(draft, name, "battle_bay_draft_team_name")
end

-- The member rows of `team` with the line-up `want` written over them (empty places keep a placeholder) -> final, written,
-- empty; nil and why when a row is not read or not written.
local function write_lineup(team, want)
  local rows, why = Rows.read(team)
  if not rows then
    return nil, "member rows: " .. tostring(why)
  end
  local used = {}
  for _, id in pairs(want) do
    used[id] = true
  end
  PLACEHOLDER[team] = PLACEHOLDER[team] or {}
  local holders = PLACEHOLDER[team]
  for _, row in ipairs(rows) do
    if holders[row.slot] == nil then
      holders[row.slot] = row.param
    end
  end
  local spare = {}
  for _, id in pairs(holders) do
    if id ~= 0 and not used[id] then
      spare[#spare + 1] = id
    end
  end
  table.sort(spare)
  local final, written, empty = {}, 0, 0
  for _, row in ipairs(rows) do
    local to = want[row.slot]
    if to == nil then
      empty = empty + 1
      to = holders[row.slot]
      if used[to] then
        to = table.remove(spare, 1) or to
      end
    end
    used[to] = true
    final[row.slot] = to
    if to ~= 0 and (row.param ~= to or row.uid ~= to) then
      if not Rows.write(row, to) then
        return nil, string.format("member row of place %d not written", row.slot)
      end
      written = written + 1
    end
  end
  return final, written, empty, #rows
end

-- The enjoy row leader of `team` set to the line-up's captain -> note.
local function write_leader(team, final, captain)
  local lead, why = leader_of(final, captain)
  local address = lead and Grid.enjoy_row(team)
  local view = address and VRFW.memory.struct("BattleBayEnjoyRow", address)
  if not view then
    return lead and "no Battle Bay row of the tile in memory (leader not written)" or "leader unchanged"
  end
  local old = view.Leader or 0
  if old == lead then
    return "leader unchanged"
  end
  if pcall(function() view.Leader = lead end) then
    return string.format("leader %s -> %s (%s)", VRFW.ids.hex_text(old), VRFW.ids.hex_text(lead), why)
  end
  warn("mirror: the tile's row leader NOT written (" .. VRFW.ids.hex_text(old) .. " stays)")
  return "leader NOT written"
end

-- CMND_VICTORYROADDELUXE_BATTLE_BAY_ACTIVE_TEAM_MIRROR (captain, line-up, team set, emblem, kit, name[, tile]) -> ok, note
function VictoryRoadDeluxe.BattleBayActiveTeamMirror(captain, lineup, set, emblem, uniform, name, tile)
  set_up_tiles()
  local dock_tile = VRFW.ids.unsigned(tonumber(tile) or 0) or 0
  local team = dock_tile ~= 0 and dock_tile or ACTIVE
  if team == 0 then
    return false, "no Active team tile"
  end
  if dock_tile ~= 0 and DOCK_OF[dock_tile] == nil then
    return false, "not a Personal Teams tile"
  end
  set = tonumber(set)
  if dock_tile == 0 and set and set >= 0 and set < TEAM_SETS then
    mirrored_set = math.floor(set)
    set_tile_set(ACTIVE, mirrored_set)
  end
  emblem, uniform = VRFW.ids.unsigned(tonumber(emblem) or 0) or 0, VRFW.ids.unsigned(tonumber(uniform) or 0) or 0
  local look = write_look(team, "tile", emblem, uniform)
  local draft_look = dock_tile ~= 0 and DRAFT_UNCHANGED or write_draft_identity(uniform, name)
  local want = parse_lineup(lineup)
  if next(want) == nil then
    return false, "empty line-up"
  end
  local final, written, empty, total = write_lineup(team, want)
  if not final then
    warn("mirror: " .. tostring(written))
    return false, written
  end
  local leader_note = write_leader(team, final, VRFW.ids.unsigned(tonumber(captain) or 0) or 0)
  local note = string.format("%d of %d member rows written, %d place(s) the team leaves empty, %s, %s, %s, team set %s",
    written, total, empty, leader_note, look, draft_look, tostring(mirrored_set))
  if written > 0 or leader_note ~= "leader unchanged" or look ~= "tile crest and kit unchanged" or draft_look ~= DRAFT_UNCHANGED then
    info("mirror: the team onto the tile: " .. note)
  end
  return true, note
end

-- The active VS team set read from the party block (the mirrored one when unreadable); nil when none.
local function active_set()
  local party = VRFW.game.global("battle_bay_party")
  local session = Grid.session()
  if party then
    local mode = session and VRFW.memory.read("u8", session + SESSION_PLAY_MODE)
    local set = VRFW.memory.read("u8", party + (mode == STORY_PLAY_MODE and PARTY_VS_SET_STORY or PARTY_VS_SET))
    if set and set < TEAM_SETS then
      return set
    end
  end
  return mirrored_set
end

-- Whether request `request` with player's team `player` is a tile's request (its own or one the native answer turned).
local function is_tile_request(request, player)
  if is_tile(player) then
    return true
  end
  return request_mark ~= nil and VRFW.memory.read("ptr", request_mark) == request
end

-- The team set of a tile's request: the tile's dock, else the active one; writes it when the request holds another.
local function write_team_set(view, player)
  local tile = player ~= 0 and player or (request_tile and VRFW.memory.read("u32", request_tile)) or 0
  local set = DOCK_OF[tile]
  if set == nil or set == Tiles.NO_DOCK then
    set = active_set()
  end
  local had = view.TeamSet
  if set == nil then
    warn("match request: the active team set is unknown: the request keeps team set " .. tostring(had))
  elseif had ~= set then
    if pcall(function() view.TeamSet = set end) then
      info(string.format("match request: team set %s -> %d", tostring(had), set))
    else
      warn("match request: the team set NOT written (" .. tostring(had) .. " stays)")
    end
  end
end

-- A tile's match request: its team set and the player's team 0 (when the native answer did not turn it); the level is VRFW level sync's (Framework/LevelSync/battle_bay.toml).
local function on_request(request)
  local view = type(request) == "number" and VRFW.memory.readable(request) and VRFW.memory.struct("BattleBayMatchRequest", request)
  if not view then
    return
  end
  local player = view.PlayerTeam or 0
  local game = VRFW.memory.read("u32", request + REQUEST_GAME) or 0
  if not is_tile_request(request, player) then
    return
  end
  info(string.format("match request: a tile (player's team %s, game %s, difficulty %s)",
    VRFW.ids.hex_text(player), VRFW.ids.hex_text(game), tostring(VRFW.memory.read("u8", request + REQUEST_DIFFICULTY))))
  write_team_set(view, player)
  if is_tile(player) then
    if pcall(function() view.PlayerTeam = 0 end) then
      info(string.format("match request: the tile %s as the player's team (explicit flag %s): turned into the player's team set",
        VRFW.ids.hex_text(player), tostring(view.ExplicitTeams)))
    else
      warn("match request: the tile as the player's team NOT turned into the player's team set (write failed)")
    end
  else
    info(string.format("match request: the tile turned natively into the player's team set, rival %s",
      VRFW.ids.hex_text(view.RivalTeam or 0)))
  end
end

VRFW.on("hook:BattleBayActiveTeamRequest", function(ev)
  set_up_tiles()
  if ACTIVE == 0 then
    return nil
  end
  local ok, why = pcall(on_request, ev.args and ev.args[2])
  if not ok then
    warn("match request failed: " .. tostring(why))
  end
  return nil
end)

-- Why a tile decided on the grid is refused; nil when it may be picked. Only the player's side plays a tile, never online.
local function refusal(menu)
  if ACTIVE == 0 or not VRFW.is_on("BattleBayActiveTeamRequest") then
    return "the hook BattleBayActiveTeamRequest is off (the tile would play its placeholder players)"
  end
  if VRFW.online_play() then
    return "online play (the other player builds this side from the tile's own team)"
  end
  local view = Grid.menu(menu)
  local campaign = view ~= nil and (view.Campaign or 0) ~= 0
  local player_one_decided = view ~= nil and (view.PlayerOneDecided or 0) ~= 0
  if not campaign and player_one_decided then
    return "the rival side (only the player's side plays a tile)"
  end
  return nil
end

VRFW.on("hook:BattleBayDecide", function(ev)
  local menu, layer_pointer, index = ev.args[1], ev.args[2], ev.args[3]
  if type(index) ~= "number" or index >= Grid.SLOTS or Grid.decided_layer(layer_pointer) ~= Grid.GRID_LAYER then
    return nil
  end
  local slot = Grid.slot(menu, index)
  if not is_tile(slot and slot.Team or 0) then
    return nil
  end
  local why = refusal(menu)
  if why then
    info("the tile in slot " .. index .. " refused (" .. why .. ")")
    return { skip = true, ret = 0 }
  end
  return nil
end)

-- The kept document as team -> template, and its entry count.
local function tile_templates(slot)
  local map, count = RUN_STORE:get(slot), 0
  for _ in pairs(map) do
    count = count + 1
  end
  return map, count
end

-- The Personal Teams tile a saved Campaign plays; 0 when none.
local function run_tile()
  local block = Block.read()
  if Block.alive(block) and not Block.lent() and is_tile(block.player) and block.player ~= ACTIVE then
    return block.player
  end
  return 0
end

-- CMND_VICTORYROADDELUXE_BATTLE_BAY_TILE_RUN -> team, template the saved Campaign plays; nil when none plays a Personal Teams tile
function VictoryRoadDeluxe.BattleBayTileRun()
  local slot = VRFW.save.doc.slot()
  local team = run_tile()
  local map, count = tile_templates(slot)
  local template = map[team]
  -- only the saved Campaign's tile stays in the document: the other picks were single matches
  if template == nil and count > 0 then
    local ok, why = VRFW.save.doc.set_aside(RUN_DOCUMENT, slot)
    RUN_STORE:forget()
    if not ok then
      warn("personal run: tile templates no saved Campaign plays not set aside (" .. tostring(why) .. ")")
    end
    info("personal run: " .. count .. " tile template(s) no saved Campaign plays dropped")
  elseif template ~= nil and count > 1 then
    RUN_STORE:put({[team] = template}, slot)
    info("personal run: " .. (count - 1) .. " tile template(s) no saved Campaign plays dropped")
  end
  if template == nil then
    return nil
  end
  return team, template
end

-- CMND_VICTORYROADDELUXE_BATTLE_BAY_RUN_SET -> the team set the saved Campaign's Personal Teams tile plays; -1 when none
function VictoryRoadDeluxe.BattleBayRunSet()
  local set = DOCK_OF[run_tile()]
  return (type(set) == "number" and set >= 0) and set or -1
end

-- CMND_VICTORYROADDELUXE_BATTLE_BAY_TILE_PLAYS (team, team set, template) -> true: the tile's matches play that team set
function VictoryRoadDeluxe.BattleBayTilePlays(team, set, template)
  set_up_tiles()
  team, set, template = VRFW.ids.unsigned(tonumber(team) or 0) or 0, math.floor(tonumber(set) or -1), math.floor(tonumber(template) or 0)
  if not is_tile(team) or team == ACTIVE or set < 0 or template < 1 then
    return false
  end
  if not set_tile_set(team, set) then
    warn("personal tile " .. VRFW.ids.hex_text(team) .. ": team set " .. set .. " not written to the hook's table")
    return false
  end
  DOCK_OF[team] = set
  local slot = VRFW.save.doc.slot()
  local map = tile_templates(slot)
  map[team] = template
  local ok, why = RUN_STORE:put(map, slot)
  if not ok then
    warn("personal tile " .. VRFW.ids.hex_text(team) .. ": template " .. template .. " not kept for the Campaign (" .. tostring(why) .. ")")
  end
  info(string.format("personal tile %s plays template %d in team set %d", VRFW.ids.hex_text(team), template, set))
  return true
end

-- CMND_VICTORYROADDELUXE_BATTLE_BAY_ACTIVE_TEAM_SYNC -> true: the saved Campaign of a team the grid no longer holds, or of a
-- Personal Teams tile whose team has no 11 starters now, is ended (the Battle Bay top menu asks before it opens).
function VictoryRoadDeluxe.BattleBayActiveTeamSync()
  set_up_tiles()
  local block = Block.read()
  if not Block.alive(block) or Block.lent() then
    return true
  end
  local why = nil
  if Grid.enjoy_rows() and not Grid.enjoy_row(block.player) then
    why = "no Battle Bay team has that id"
  elseif DOCK_READY[block.player] == false then
    why = "its team has no 11 starters now"
  end
  if why == nil then
    return true
  end
  if Block.clear() then
    info(string.format("top menu sync: the saved Campaign of team %s ended (%s)", VRFW.ids.hex_text(block.player), why))
  else
    warn(string.format("top menu sync: the saved Campaign of team %s could not be ended (%s)", VRFW.ids.hex_text(block.player), why))
  end
  return true
end
