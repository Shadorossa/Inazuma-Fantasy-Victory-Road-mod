-- The running Tournament's and League's states, each in its own save document per slot (one saved run per mode: the
-- Campaign keeps the game's own block, the Tournament and the League their documents, and none replaces another), and
-- the copy of the Campaign's block kept while a run's match borrows it (docs/framework/modes-hub.md section 20). The
-- documents are staged: they reach the slot's files with the game's own save of the slot, as the Campaign's block does
-- (section 20b), and a run that ends or is abandoned leaves a staged «no run» document.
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
Shared.PENDING_SETTINGS = nil -- the grid settings text of the run waiting for its start (battle_bay_run_settings.lua)
Shared.FAILED = nil
Shared.failures = 0   -- starts that failed this session (the grid's feed)
Shared.starts = 0     -- runs started this session (the menus tell a new run from the saved one by it)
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

-- Whether `run` lent its match to the game: the player's next one, or one of other teams he watches (run.watch), which an
-- ended run may lend too.
local function lent(run)
  return run ~= nil and run.loaded == true and (not run.outcome or run.watch ~= nil)
end

-- The open match of other teams `run` lent (a row of T.open_matches); nil when it lent none.
local function watched_match(run)
  local watch = run.watch
  for _, open in ipairs(watch and T.open_matches(run) or {}) do
    if open.group == watch.group and open.index == watch.index then
      return open
    end
  end
  return nil
end

-- The document a mode keeps once its run ended or was abandoned (a staged write never empties a file).
local function no_run()
  return { v = RUN_VERSION, none = true }
end

local STORES = {}
for kind, name in pairs(DOCS) do
  STORES[kind] = VRFW.save.doc.new(name, {
    aside = false,
    stage = true,
    log = "tournament",
    default = function() return nil end,
    decode = function(doc)
      if doc.none then return doc end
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

-- Stages `doc` as mode `kind`'s document of the active slot (written with the game's save of the slot).
local function stage(kind, doc)
  local n = VRFW.slots.active()
  local done, why = STORES[kind]:put(doc, n)
  if not done then
    warn(DOCS[kind] .. " (slot " .. n .. ") not staged: " .. tostring(why))
  end
  return done
end

-- Stages mode `kind`'s «no run» document when the slot holds a run of that mode (`why`: how the run ended).
local function close_run(kind, why)
  local doc, state = STORES[kind]:load(VRFW.slots.active())
  if state == "new" or (state == "ok" and doc.none) then
    return
  end
  if stage(kind, no_run()) then
    info(DOCS[kind] .. ": no run staged (" .. tostring(why) .. ")")
  end
end

local function save()
  if not Shared.RUN then
    return
  end
  local kind = kind_of(Shared.RUN.fmt)
  if Shared.RUN.outcome and not lent(Shared.RUN) then
    close_run(kind, Shared.RUN.outcome)
    return
  end
  stage(kind, Shared.RUN)
end

local function load()
  local n = VRFW.slots.active()
  if Shared.RUN_SLOT == run_key() then
    return Shared.RUN
  end
  local kind = Shared.KIND
  Shared.RUN, Shared.RUN_SLOT = nil, run_key()
  local doc, state = STORES[kind]:load(n)
  if state == "ok" and doc.none then
    return nil
  end
  if state == "ok" and doc.outcome and not lent(doc) then
    close_run(kind, doc.outcome)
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
      if state == "ok" and not doc.none and lent(doc) then
        select_kind(kind)
        return
      end
    end
  end
end

-- The running run of mode `kind`, nil when none: the selected mode keeps its selection, another mode's run is only read.
local function run_of(kind)
  local run
  if kind == Shared.KIND then
    run = load()
  else
    run = STORES[kind]:get(VRFW.slots.active())
  end
  return run ~= nil and not run.none and not run.outcome and run or nil
end

-- Whether the mode of run format `fmt` ("knockout", "groups", "league"; nil = the selected mode) has a saved run.
local function running(fmt)
  local kind = fmt ~= nil and kind_of(fmt) or Shared.KIND
  if kind == Shared.KIND then
    return load() ~= nil
  end
  return run_of(kind) ~= nil
end

local function drop(why)
  close_run(Shared.KIND, why)
  Shared.RUN = nil
end

-- The run held in memory is read again from its document after the slot is loaded or a game reset: what the game's
-- save did not take is gone with the game's own state, as with the Campaign's block.
local function forget_run()
  Shared.RUN, Shared.RUN_SLOT = nil, nil
  return nil
end
VRFW.on("save:slot_load", forget_run)
VRFW.on("game:reset", forget_run)

-- the block holds this run's lent match (player team and first rival; the two teams of a watched match)
local function block_is_run(b, run)
  if not b or not run.sess then
    return false
  end
  local player, rival = run.sess.player, run.sess.r1
  if run.watch then
    player, rival = run.watch.player, run.watch.rival
  end
  return b.player == player and b.rivals[1] == rival and b.rivals[1] ~= 0
end

local function write_block(run)
  if not Block.session() or not run.sess then
    return false
  end
  if run.watch then
    local written = Block.write(run.sess.game, run.sess.diff, run.watch.player, { run.watch.rival }, 0)
    if written then
      info(string.format("a match to watch: %s against %s (the Campaña's block borrowed)",
        VRFW.ids.hex_text(run.watch.player), VRFW.ids.hex_text(run.watch.rival)))
    else
      warn("campaign block not written")
    end
    return written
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

-- Drops the kept copy of the campaign block (a staged «no copy», campaign_block.lua).
local function campaign_copy_off()
  local done, why = Block.release(CAMP_BLOB)
  if not done then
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
Shared.run_of = run_of
Shared.run_key = run_key
Shared.lent = lent
Shared.watched_match = watched_match
Shared.block_is_run = block_is_run
Shared.write_block = write_block
Shared.CAMP_BLOB = CAMP_BLOB
Shared.campaign_copy_off = campaign_copy_off
