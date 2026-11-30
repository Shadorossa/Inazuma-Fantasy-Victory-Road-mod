-- The running Tournament's and League's states, each in its own save document per slot (one saved run per mode: the
-- Campaign keeps the game's own block, the Tournament and the League their documents, and none replaces another), and
-- the copy of the Campaign's block kept while a run's match borrows it (docs/framework/modes-hub.md section 20).
local Shared = require "lib/battle_bay/tournament/context"
local T = require "lib/battle_bay/tournament/rules"
local Block = require "lib/battle_bay/campaign_block"
local Tn = Shared.Tn
local BLOB = Shared.BLOB
local RUN_VERSION = Shared.RUN_VERSION
local info = Shared.info
local warn = Shared.warn

Shared.RUN, Shared.RUN_SLOT = nil, nil
Shared.ARMED = nil
Shared.PENDING = nil
Shared.PENDING_DIFF = nil
Shared.FAILED = nil
Shared.POOL = nil
Shared.POOL_LEAGUE = nil
Shared.PLAYED = nil
Shared.LIVE = nil
Shared.final_request = nil

-- The save document of each mode's run: the Tournament (knockout, groups then knockout) and the League.
local DOCS = { tournament = BLOB, league = Shared.LEAGUE_BLOB }
-- The mode the commands work on (Shared.select): a hub card or an arm chooses it, a match played keeps it.
Shared.KIND = "tournament"

-- the mode of a run format ("knockout", "groups", "league")
local function kind_of(fmt)
  return fmt == "league" and "league" or "tournament"
end

local STORES = {}
for kind, name in pairs(DOCS) do
  STORES[kind] = VRFW.save.doc.new(name, {
    aside = false,
    log = "tournament",
    default = function() return nil end,
    decode = function(doc)
      if doc.v ~= RUN_VERSION then return nil, "version: no run" end
      if kind_of(doc.fmt) ~= kind then return nil, "a " .. tostring(doc.fmt) .. " run is no " .. kind end
      return doc
    end,
  })
end

-- the cache key of the selected mode's run in the active slot
local function run_key()
  return tostring(VRFW.slots.active()) .. ":" .. Shared.KIND
end

-- Selects the mode the commands work on ("tournament" or "league"); its run is read on the next load.
local function select_kind(kind)
  if DOCS[kind] ~= nil and kind ~= Shared.KIND then
    Shared.KIND = kind
    info("mode selected: " .. kind)
  end
end

local function blob_off(kind, why)
  local n, name = VRFW.slots.active(), DOCS[kind]
  if type(VRFW.save.doc.read_text(name, n)) == "string" then
    local ok2, where = VRFW.save.doc.set_aside(name, n)
    info(name .. " (slot " .. n .. ") put aside (" .. why .. "): " .. tostring(ok2 and where or "failed"))
  end
end

local function save()
  if not Shared.RUN then
    return
  end
  local kind = kind_of(Shared.RUN.fmt)
  if Shared.RUN.outcome then
    blob_off(kind, Shared.RUN.outcome)
    return
  end
  local n = VRFW.slots.active()
  local done, why = STORES[kind]:write(Shared.RUN, n, true)
  if not done then
    warn(DOCS[kind] .. " (slot " .. n .. ") not written: " .. tostring(why))
  end
end

local function load()
  local n = VRFW.slots.active()
  if Shared.RUN_SLOT == run_key() then
    return Shared.RUN
  end
  local kind = Shared.KIND
  Shared.RUN, Shared.RUN_SLOT = nil, run_key()
  local doc, state = STORES[kind]:load(n)
  if state == "ok" and doc.outcome then
    local aside, why = VRFW.save.doc.set_aside(DOCS[kind], n)
    if not aside then
      warn(DOCS[kind] .. " (slot " .. n .. ") stays on record after its run ended: " .. tostring(why))
    end
    Tn.stale = string.format("an ended %s (%s)", tostring(doc.fmt), tostring(doc.outcome))
  elseif state == "ok" then
    Shared.RUN = doc
    info(string.format("%s of slot %d: %s / %d teams%s, %d match(es) played, stage %s", kind, n, doc.fmt, doc.size,
      doc.double and " (home and away)" or "", doc.k, tostring(doc.stage)))
  end
  return Shared.RUN
end

-- The mode whose run lent its match to the game (its match is loaded) is selected, so the result after the match lands
-- in that run whichever mode was selected since.
local function select_loaded()
  if Shared.RUN ~= nil and Shared.RUN.loaded and Shared.RUN_SLOT == run_key() then
    return
  end
  local n = VRFW.slots.active()
  for kind, store in pairs(STORES) do
    if kind ~= Shared.KIND then
      local doc, state = store:load(n)
      if state == "ok" and doc.loaded and not doc.outcome then
        select_kind(kind)
        return
      end
    end
  end
end

-- Whether the mode of run format `fmt` ("knockout", "groups", "league"; nil = the selected mode) has a saved run.
local function running(fmt)
  local kind = fmt ~= nil and kind_of(fmt) or Shared.KIND
  if kind == Shared.KIND then
    return load() ~= nil
  end
  -- another mode's run: read from its document, the selected mode's run stays unchanged
  local n = VRFW.slots.active()
  local doc, state = STORES[kind]:load(n)
  return state == "ok" and not doc.outcome
end

local function drop(why)
  blob_off(Shared.KIND, why)
  Shared.RUN = nil
end

-- the block holds this run (player team and first rival)
local function block_is_run(b, run)
  return b and run.sess and b.player == run.sess.player and b.rivals[1] == run.sess.r1 and b.rivals[1] ~= 0
end

local function write_block(run)
  if not Block.session() or not run.sess then
    return false
  end
  local opp = T.opponent(run)
  if opp == 0 then
    return false
  end
  run.sess.r1 = run.teams[opp]
  local ok = Block.write(run.sess.game, run.sess.diff, run.sess.player, { run.teams[opp] }, 0)
  if ok then
    info(string.format("match %d/%d: rival %s (the Campaña's block borrowed)", run.k + 1, T.run_matches(run),
      VRFW.ids.hex_text(run.teams[opp])))
  else
    warn("campaign block not written")
  end
  return ok
end

local CAMP_BLOB = "battle_bay_tournament_campaign.json"

-- Puts the kept copy of the campaign block aside.
local function campaign_copy_off()
  local aside, why = VRFW.save.doc.set_aside(CAMP_BLOB, VRFW.slots.active())
  if not aside then
    warn(CAMP_BLOB .. " stays on record: " .. tostring(why))
  end
end


function Tn.armed()
  return Shared.ARMED ~= nil
end

function Tn.note_pool(n, list, player)
  if type(n) == "number" and n >= 0 then
    Shared.POOL = n
  end
  if type(list) == "table" then
    local ok, a, b = pcall(function()
      local x = Tn.excluded(list)
      return #Tn.league_pool(x, player or 0, false), #Tn.league_pool(x, player or 0, true)
    end)
    if ok then
      Shared.POOL_LEAGUE = { a, b }
    end
  end
end

-- The names the later parts of the Tournament read.
Shared.save = save
Shared.load = load
Shared.drop = drop
Shared.select = select_kind
Shared.select_loaded = select_loaded
Shared.kind_of = kind_of
Shared.running = running
Shared.run_key = run_key
Shared.block_is_run = block_is_run
Shared.write_block = write_block
Shared.CAMP_BLOB = CAMP_BLOB
Shared.campaign_copy_off = campaign_copy_off
