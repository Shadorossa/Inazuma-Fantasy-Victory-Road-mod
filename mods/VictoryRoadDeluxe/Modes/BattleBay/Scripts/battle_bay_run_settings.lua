-- vrfw: budget = 5000000, memory_kb = 65536, allow = ["save", "flags"], after = "battle_bay_difficulty.lua"
-- The Campaign grid's settings (music, commentator) kept in the save slot, bound to the run they start and applied to
-- each of its matches
-- Victory Road Deluxe, Battle Bay part: the settings (Ajustes) of the Campaign grid, which a Campaign, Draft, Tournament
-- or League takes at its start for all its matches. The level of the «Dificultad» row is battle_bay_difficulty.lua's
-- (scope "run"); this script keeps the «Música» and «Comentarista» picks per save slot, makes the settings text a run
-- keeps (level, music, commentator and, for «al azar», the lists drawn from), binds that text to the Campaign it started
-- and answers, for each match of a run, the level to play and the commentator, the music written into the match's
-- request (MatchStartRequest.Bgm). The graft victoryroaddeluxe_battle_bay_draft (run_settings.lua, run_match.lua) draws
-- the rows and asks; the Tournament and League keep their text in their run (battle_bay_tournament.lua).
VictoryRoadDeluxe = VictoryRoadDeluxe or {}

local Block = require "lib/battle_bay/campaign_block"
local Keys = require "lib/battle_bay/state_keys"
local Tiles = require "lib/battle_bay/tiles"

local info, warn = VRFW.logger("VictoryRoadDeluxe.BattleBayRunSettings")

-- The values of a «Música» pick: the stadium's own music, one drawn per match, or one track (its BGM id).
local MUSIC_DEFAULT, MUSIC_RANDOM, MUSIC_TRACK = "default", "random", "track"
-- The values of a «Comentarista» pick: one drawn per match, or one commentator (his id).
local COMMENTATOR_RANDOM, COMMENTATOR_PERSON = "random", "person"

local CHOICES_VERSION = 1
local CHOICES = VRFW.save.doc.new("battle_bay_run_settings.json", {
  aside = false,
  log = "Battle Bay run settings",
  version = CHOICES_VERSION,
  default = function()
    return { version = CHOICES_VERSION, music = { kind = MUSIC_DEFAULT, id = 0 }, commentator = { kind = COMMENTATOR_RANDOM, id = 0 } }
  end,
})

local BOUND_VERSION = 1
local BOUND = VRFW.save.doc.new("battle_bay_campaign_settings.json", {
  aside = false,
  stage = true, -- written with the game's own save, as the Campaign it belongs to
  log = "Battle Bay Campaign settings",
  version = BOUND_VERSION,
  default = function() return nil end,
  decode = function(document)
    if type(document.settings) ~= "string" then
      return nil, "no settings"
    end
    return document
  end,
})

-- The settings text waiting for the Campaign its start makes (CMND_..._RUN_SETTINGS_CAMPAIGN_BIND), and the Campaign's
-- fields before that start (a start that made no new Campaign binds nothing).
local pending = nil
-- The music to write into the next match request, and the rival that match must have.
local armed = nil

-- The ids of a comma-separated text.
local function ids_of(text)
  local ids = {}
  for word in string.gmatch(type(text) == "string" and text or "", "[^,]+") do
    local id = tonumber(word)
    if id ~= nil and id ~= 0 then
      ids[#ids + 1] = id
    end
  end
  return ids
end

-- The picks of the active slot.
local function choices()
  return CHOICES:load(Block.slot()) or CHOICES:new_doc()
end

-- CMND_VICTORYROADDELUXE_BATTLE_BAY_RUN_SETTINGS -> music kind, music id, commentator kind, commentator id.
function VictoryRoadDeluxe.BattleBayRunSettings()
  local doc = choices()
  return doc.music.kind, doc.music.id or 0, doc.commentator.kind, doc.commentator.id or 0
end

-- The kinds each row offers.
local KINDS = {
  music = { [MUSIC_DEFAULT] = true, [MUSIC_RANDOM] = true, [MUSIC_TRACK] = true },
  commentator = { [COMMENTATOR_RANDOM] = true, [COMMENTATOR_PERSON] = true },
}

-- CMND_VICTORYROADDELUXE_BATTLE_BAY_RUN_SETTINGS_SET(row, kind, id) -> true when the pick is kept for the save slot.
function VictoryRoadDeluxe.BattleBaySetRunSettings(row, kind, id)
  if KINDS[row] == nil or not KINDS[row][kind] then
    warn("pick " .. tostring(row) .. " = " .. tostring(kind) .. " is not offered: not kept")
    return false
  end
  local doc = choices()
  doc[row] = { kind = kind, id = type(id) == "number" and id or 0 }
  local written, why = CHOICES:write(doc, Block.slot(), true)
  if not written then
    warn("pick " .. row .. " not kept (" .. tostring(why) .. ")")
    return false
  end
  info(string.format("pick %s = %s %s kept", row, kind, VRFW.ids.hex_text(doc[row].id)))
  return true
end

-- CMND_VICTORYROADDELUXE_BATTLE_BAY_RUN_SETTINGS_TAKE(level, music_pool, commentator_pool) -> the settings text of a run
-- that starts now: the level (value name of the row «Rival difficulty»), the picks, and the lists a «random» pick draws
-- from (comma-separated ids, the menu's own lists).
function VictoryRoadDeluxe.BattleBayTakeRunSettings(level, music_pool, commentator_pool)
  if type(level) ~= "string" or level == "" then
    warn("settings: no level")
    return false
  end
  local doc = choices()
  local settings = { level = level, music = doc.music, commentator = doc.commentator }
  if doc.music.kind == MUSIC_RANDOM then
    settings.music_pool = ids_of(music_pool)
  end
  if doc.commentator.kind == COMMENTATOR_RANDOM then
    settings.commentator_pool = ids_of(commentator_pool)
  end
  return VRFW.json.encode(settings)
end

-- CMND_VICTORYROADDELUXE_BATTLE_BAY_RUN_SETTINGS_CAMPAIGN_BIND(text) -> true: the Campaign the next start makes keeps
-- the settings `text`.
function VictoryRoadDeluxe.BattleBayBindCampaignSettings(text)
  if type(text) ~= "string" then
    return false
  end
  local block = Block.read()
  pending = { text = text, before = Block.alive(block) and { index = block.index, stamp = Block.stamp({}, block) } or nil }
  return true
end

-- Whether `block` is another Campaign than the one `before` describes.
local function is_new_campaign(block, before)
  return before == nil or block.index ~= before.index or not Block.stamped(before.stamp, block)
end

-- After every grid decide: a start that made a new Campaign binds the pending settings to it.
VRFW.on("hook:BattleBayDecide:post", function()
  local p = pending
  pending = nil
  if p == nil then
    return nil
  end
  local block = Block.read()
  if not Block.alive(block) or Block.lent() or block.index ~= 0 or not is_new_campaign(block, p.before) then
    return nil
  end
  local document = Block.stamp({ version = BOUND_VERSION, settings = p.text }, block)
  local written, why = BOUND:write(document, Block.slot())
  if not written then
    warn("Campaign settings not kept (" .. tostring(why) .. "): its matches play the stored rival level")
    return nil
  end
  info("Campaign settings kept: " .. p.text)
  return nil
end)

-- The settings text of the Campaign in `block`, nil when it keeps none (started before the settings existed).
local function campaign_settings(block)
  local document = BOUND:load(Block.slot())
  return Block.stamped(document, block) and document.settings or nil
end

-- One id of `pool` (0 when empty).
local function drawn(pool)
  if type(pool) ~= "table" or #pool == 0 then
    return 0
  end
  return pool[VRFW.random.int(1, #pool)]
end

-- The level name and commentator id of the next match of a run with settings `text`; the music is armed for its
-- request (the match against the rival the Campaign's fields hold now).
local function match_of(text)
  local okj, settings = pcall(VRFW.json.decode, text)
  if not okj or type(settings) ~= "table" or type(settings.level) ~= "string" then
    warn("settings text not readable: " .. tostring(text))
    return false
  end
  local music = 0
  if settings.music.kind == MUSIC_RANDOM then
    music = drawn(settings.music_pool)
  elseif settings.music.kind == MUSIC_TRACK then
    music = settings.music.id or 0
  end
  local commentator = settings.commentator.kind == COMMENTATOR_RANDOM and drawn(settings.commentator_pool) or (settings.commentator.id or 0)
  local block = Block.read()
  local rival = block and block.rivals[(block.index or 0) + 1] or nil
  armed = (music ~= 0 and rival ~= nil) and { music = music, rival = VRFW.ids.unsigned(rival) } or nil
  info(string.format("match settings: level %s, music %s, commentator %s", settings.level, VRFW.ids.hex_text(music), VRFW.ids.hex_text(commentator)))
  return settings.level, commentator
end

-- CMND_VICTORYROADDELUXE_BATTLE_BAY_RUN_SETTINGS_MATCH(text) -> the level name and the commentator id (0 = the game's)
-- of the next match of the run with settings `text`; false when unreadable.
function VictoryRoadDeluxe.BattleBayRunMatchSettings(text)
  local ok, level, commentator = pcall(match_of, text)
  if not ok then
    warn("match settings: " .. tostring(level))
    return false
  end
  return level, commentator
end

-- CMND_VICTORYROADDELUXE_BATTLE_BAY_RUN_SETTINGS_CAMPAIGN_MATCH -> as _MATCH for the Campaign's next match; false when
-- the Campaign's fields are lent (another mode's match) or the Campaign keeps no settings.
function VictoryRoadDeluxe.BattleBayCampaignMatchSettings()
  local block = Block.read()
  if not Block.alive(block) or Block.lent() then
    return false
  end
  local draft = Tiles.draft_team()
  if draft ~= 0 and VRFW.ids.unsigned(block.player or 0) == draft then
    -- the Draft script puts the Campaign's drafted squad on the rows (another run's may be there)
    pcall(VRFW.signal, Keys.draft_run_squad("campaign"))
  end
  local text = campaign_settings(block)
  if text == nil then
    info("Campaign match: no settings kept for this Campaign (the stored rival level plays)")
    return false
  end
  return VictoryRoadDeluxe.BattleBayRunMatchSettings(text)
end

-- The armed music goes into the request of the match against its rival; any other request drops it.
VRFW.on("match:start_request", function(ev)
  local a = armed
  armed = nil
  if a == nil then
    return nil
  end
  local request = ev.args and ev.args[2]
  local view = type(request) == "number" and VRFW.memory.readable(request) and VRFW.memory.struct("BattleBayMatchRequest", request) or nil
  if view == nil or VRFW.ids.unsigned(view.RivalTeam or 0) ~= a.rival then
    info("armed music dropped: the request is another match")
    return nil
  end
  if pcall(function() view.Bgm = a.music end) then
    info("music " .. VRFW.ids.hex_text(a.music) .. " written into the match request")
  else
    warn("music " .. VRFW.ids.hex_text(a.music) .. " NOT written: the match plays its own music")
  end
  return nil
end)
