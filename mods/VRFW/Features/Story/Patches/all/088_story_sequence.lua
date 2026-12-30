-- lua_patch.scope: lazy

-- The story sequence player (docs/framework/story-sequence.md), in every menu VM: plays the steps of a
-- VRFW.Story.Sequence (Features/Story/Scripts/story_sequence.lua) in order and keeps the next step per save slot (a save value of
-- the declaring mod). A movie step plays a row of the movie table (VRFW.movie). A talk step plays its [[VRFW.Talk]] as the retail bust-up talk (hold Y skips it); a match step
-- starts its chain tile's game as the sequence's friendly with the player's own active team, and the scene that
-- comes back records the result (`returned`) and plays on; a reward step opens and pays its chain chest once.
-- Nothing runs at chunk load: it only defines functions.
if VRFW.story_sequence == nil then
  local S = {
    GET = VRFW.commands.VRFW_STORY_SEQUENCE_GET,       -- CMND_VRFW_STORY_SEQUENCE_GET (script VRFW)
    LEVEL_SYNC = VRFW.commands.VRFW_LEVEL_SYNC_NEXT,   -- CMND_VRFW_LEVEL_SYNC_NEXT (script VRFW, level-sync.md §6)
    TALK_ID = VRFW.commands.VRFW_TEAM_TALK_ID,         -- CMND_VRFW_TEAM_TALK_ID (team type)
    TALK_CAST = VRFW.commands.VRFW_TALK_CAST,          -- CMND_VRFW_TALK_CAST (template, key, value, ...): a run-time cast talk
    SAVE_GET = VRFW.commands.VRFW_SAVE_GET,
    SAVE_SET = VRFW.commands.VRFW_SAVE_SET,
    -- the retail bust-up talk event (talk-cast.md §2), played over the menus by VRFW.event_scene as a plain talk
    EVENT = 3555468931,       -- crc32("bustup_talk_vs_route")
    -- the game's own talk lookup (prog_common RunBustupTalkEvent, the talk window's OnOpenLayer): (crc32(talk), what)
    TALK_DATA = 2036223555,
    TALK_DATA_INDEXED = 2,     -- what: true when the talk is in the game's boot index
    TALK_DATA_BACKGROUND = 0,  -- what: true and the talk's still from the loaded chapter, nothing when it has no such talk
    LIVE_TALK = VRFW.commands.VRFW_ANIM_LIVE_TALK,     -- ("index"): one build step of the game's talk index -> complete;
                                                       -- ("prep", 0, name): the loaded chapter forgotten -> ok, why
    TALK_INDEX_WAIT = 1800,     -- frames (one build step each) the game's talk index may take to complete
    FADE = VRFW.commands.FADE,                         -- (1 covers | 0 uncovers, seconds)
    FADE_SECONDS = VRFW.reset.FADE_SECONDS,  -- the menu hand-off fade (one source: 004_reset.lua)
    OWNER = VRFW.chain.OWNER,   -- the framework's save values (the chain player's owner: a match step plays a chain tile)
    PENDING = "story.pending",  -- "<sequence key>|<step>|<replay 0/1>" of the match being played; written at once
    -- (set and cleared): a friendly that returns to the title loads the slot from its file, which drops unsaved mod data
    sequences = {},             -- key -> sequence (per VM)
    moved_on = nil,             -- The sequence key whose match `returned` just said was won (per VM), so `play` goes on.
  }
  --- Advanced: Namespace: the story sequence player.
  VRFW.story_sequence = S

  -- the step kinds that only show something: a run of them plays under one cover
  local SCENES = { talk = true, movie = true }

  -- the arguments as one text: a loader log line takes at most 8 values, so every line of the player is one value
  local function text_of(...)
    local parts = {}
    for i = 1, select("#", ...) do
      parts[i] = tostring((select(i, ...)))
    end
    return table.concat(parts, " ")
  end

  local logger
  -- one step of a sequence (loader.log, `lua log: story_sequence: <text>`)
  local function log(...)
    logger = logger or VRFW.logger.new("story_sequence")
    logger(text_of(...))
  end

  -- a failure the player sees (a talk, reward or match that does not play): a warning, tagged `[issues]`
  local function warn(...)
    logger = logger or VRFW.logger.new("story_sequence")
    logger.warn(text_of(...))
  end

  local function call(cmd, ...)
    return VRFW.host.command(cmd, ...)
  end

  --- Advanced: The sequence `key` (<mod>.<id>) as declared, or nil and why (read once per VM).
  function S.get(key)
    if S.sequences[key] ~= nil then return S.sequences[key] end
    local seq, why = VRFW.host.command(S.GET, key)
    if type(seq) ~= "table" or type(seq.steps) ~= "table" then
      return nil, tostring(why or "no story sequence " .. tostring(key))
    end
    S.sequences[key] = seq
    return seq
  end

  local function save_key(seq, replay)
    return "story." .. seq.key .. (replay and ".replay" or "")
  end

  -- the next step (1-based) of `seq` in this save slot: past the last one = finished
  local function next_step(seq, replay)
    local n = tonumber((VRFW.host.command(S.SAVE_GET, seq.mod, save_key(seq, replay), replay and 0 or 1))) or 1
    return math.max(replay and 0 or 1, math.floor(n))
  end

  local function set_next(seq, n, replay)
    call(S.SAVE_SET, seq.mod, save_key(seq, replay), n, 1)
  end

  --- Advanced: The state of sequence `key` in this save slot: { next, count, finished, replaying }, or nil and why.
  function S.state(key)
    local seq, why = S.get(key)
    if seq == nil then return nil, why end
    local n = next_step(seq, false)
    return { next = n, count = #seq.steps, finished = n > #seq.steps, replaying = next_step(seq, true) > 0 }
  end

  --- Advanced: Sequence `key` starts from its first step again in this save slot (written to the save at once).
  function S.reset(key)
    local seq, why = S.get(key)
    if seq == nil then
      warn("reset", key, "refused:", why)
      return false
    end
    set_next(seq, 1, false)
    set_next(seq, 0, true)
    log("reset", key)
    return true
  end

  --- Advanced: Whether the story `key` a mode's entry plays (menu scene `entry_story`) has steps left in this save slot.
  --- With the debug switch `restart_story` on it starts again first, so every entry plays it; the second answer says so.
  function S.entry_due(key)
    local restart = call(VRFW.commands.VRFW_DEBUG_SWITCH, "restart_story")
    restart = (restart == true or restart == 1) and S.reset(key)
    local state, why = S.state(key)
    if state == nil then
      warn("entry story", key, "skipped:", why)
      return false, false
    end
    return not state.finished, restart
  end

  --- Advanced: The chain board and tile index of step `step` of `seq`, or nil and why.
  function S.tile(seq, step)
    local b = VRFW.chain.by_key(seq.chain)
    if b == nil then return nil, nil, "no chain " .. tostring(seq.chain) end
    for t, tile in ipairs(b.tiles) do
      if tile.id == step.tile then return b, t end
    end
    return nil, nil, string.format("chain %s has no tile %s", seq.chain, step.tile)
  end

  -- The talk start finds a talk's chapter file in the game's talk index, which the field scene builds a step a frame.
  -- Reached from the title through menus only it may never have been built: the talk then starts with no chapter (no
  -- cast, an empty text box over its still) and ends by itself (talk-cast.md §2). One build step a frame until it is
  -- complete; true when it is, else false and why. Call it from a coroutine.
  local function talk_index()
    for steps = 0, S.TALK_INDEX_WAIT do
      local done, why = call(S.LIVE_TALK, "index")
      if done == true then
        if steps > 0 then log("talk index", "built in", steps, "step(s)") end
        return true
      end
      if type(why) == "string" then return false, why end
      coroutine.yield()
    end
    return false, "not complete after " .. S.TALK_INDEX_WAIT .. " build steps"
  end

  --- Advanced: Plays the [[VRFW.Talk]] `talk` (<mod>.<name>) as the retail bust-up talk over the menus; answers true
  --- when it ran. `on_cover(on)` (optional) runs before the talk shows (true) and after it ended (false): the caller
  --- hides its screen meanwhile. Call it from a coroutine: it yields every frame until the talk ends.
  -- what the game's own talk lookups answer for talk name `id`, as one text: whether the boot index holds it, and the
  -- still the loaded chapter gives it (none: the loaded chapter has no such talk, the talk window gets no lines)
  local function game_view(id)
    local key = VRFW.crc32(id)
    local indexed = call(S.TALK_DATA, key, S.TALK_DATA_INDEXED) == true
    local found, still = call(S.TALK_DATA, key, S.TALK_DATA_BACKGROUND)
    local shown = found == true and type(still) == "string" and still ~= "" and still or "none"
    return string.format("in the boot index %s, still in the loaded chapter %s", tostring(indexed), shown), shown ~= "none"
  end

  -- plays the built talk `id` of chapter `chapter` (0: the chapter the boot index holds for it) as the retail bust-up
  -- talk over the menus; `talk` names it in the log. True when it ran. Call it from a coroutine.
  local function play_built(talk, id, chapter, on_cover)
    local indexed, unindexed = talk_index()
    if not indexed then
      warn("talk", talk, id, "skipped: the game's talk index is not built:", tostring(unindexed))
      return false
    end
    log("talk", talk, id, "talk index complete")
    -- the talk start keeps using the chapter the game holds loaded: forgotten (its index entry checked), it reads the
    -- talk's chapter file served now, with its cast and lines, as the event editor's live talks do (talk-cast.md §2)
    local prepared, unprepared = call(S.LIVE_TALK, "prep", chapter, id)
    if prepared ~= true then
      warn("talk", talk, id, "skipped: not prepared:", tostring(unprepared))
      return false
    end
    log("talk", talk, id, "prepared:", tostring(unprepared))
    local has_lines
    local ran, phase, _, running = VRFW.event_scene.play(S.EVENT, {
      name = id, text = id, plain = true, kind = "talk", label = "talk " .. talk .. " " .. id, on_cover = on_cover,
      hold_skip = true,
      on_running = function()
        local seen
        seen, has_lines = game_view(id)
        log("talk", talk, id, "running:", seen)
      end,
    })
    if ran and has_lines == false then
      warn("talk", talk, id, "closed after", running, "running frames with no lines: the loaded chapter has no", id,
        "(" .. game_view(id) .. ")")
    elseif ran then
      log("talk", talk, id, "played:", phase)
    end
    return ran
  end

  function S.talk(talk, on_cover)
    local id = VRFW.host.command(S.TALK_ID, talk)
    if type(id) ~= "string" or id == "" then
      warn("talk", talk, "skipped: it was not built (see the build's team type report)")
      return false
    end
    log("talk", talk, "is", id)
    return play_built(talk, id, 0, on_cover)
  end

  --- Advanced: Builds the talk of template `template` (<mod>.<name>, talk-cast.md §1) with `values` (placeholder ->
  --- text) and plays it as S.talk does; true when it ran. Call it from a coroutine.
  function S.cast_talk(template, values, on_cover)
    local args = {}
    for k, v in pairs(values) do
      args[#args + 1] = k
      args[#args + 1] = tostring(v)
    end
    local ok, id, chapter = call(S.TALK_CAST, template, table.unpack(args))
    if ok ~= true then
      warn("talk", template, "not built:", tostring(id))
      return false
    end
    log("talk", template, "built as", id, "in chapter", chapter)
    return play_built(template, id, chapter, on_cover)
  end

  -- pays reward step `step` of `seq` once (a chest already paid gives nothing again); true when it is settled. With
  -- `claim_later` the step only opens the chest: the caller pays it (a rewards pass where the player claims it).
  local function reward(seq, step, claim_later)
    local b, t, why = S.tile(seq, step)
    if b == nil then
      warn("reward", seq.key, why)
      return false
    end
    if VRFW.chain.done(b, t) and VRFW.chain.paid(b, t) then return true end
    if not VRFW.chain.done(b, t) then VRFW.chain.open_chest(b, t) end
    if claim_later then
      log("reward", seq.key, step.tile, "chest opened: the caller claims it")
      return true
    end
    local given, wait = VRFW.chain.pay(b, t)
    log("reward", seq.key, step.tile, given ~= nil and (#given .. " given") or ("waits: " .. tostring(wait)))
    return given ~= nil
  end

  -- pays every reward step before step `upto` of `seq` whose chest is open and not paid. The sequence's next step is
  -- written at once and a chest's pay (items and paid mark) with the game save, so a pay the game did not save is made
  -- again here and a reward the sequence went past is never lost.
  local function settle_rewards(seq, upto)
    for i = 1, upto - 1 do
      local step = seq.steps[i]
      if step.kind == "reward" then
        local b, t = S.tile(seq, step)
        if b ~= nil and VRFW.chain.done(b, t) and not VRFW.chain.paid(b, t) then
          log("reward", seq.key, step.tile, "opened and not paid in the save: paid again")
          reward(seq, step, false)
        end
      end
    end
  end

  -- starts match step `n` of `seq`; true when the start went ahead (the scene then leaves for the match)
  local function match(seq, n, replay, opts)
    local step = seq.steps[n]
    local b, t, why = S.tile(seq, step)
    local tile = b ~= nil and b.tiles[t] or nil
    if tile == nil or (tile.game or 0) == 0 then
      warn("match", seq.key, n, why or "the tile has no game")
      return false
    end
    if #step.guests > 0 then
      log("match", seq.key, n, #step.guests, "guest(s) declared: not applied yet, the player's own team plays alone")
    end
    if (tile.own_team or 0) ~= 0 then
      -- a story match fields the story's fixed team for the player at the story's level: no sync of the player's team
      log("match", seq.key, "step", n, "story match: the player fields team", string.format("0x%08X", tile.own_team),
        "against team", string.format("0x%08X", tile.team or 0), "level", tile.level)
    elseif step.level_sync then
      -- the player's team plays at the tile's level, as the rival does; a refused sync plays at the players' own levels
      local synced, refused = call(S.LEVEL_SYNC, tile.game, tile.level or 0)
      log("match", seq.key, n, "level sync", tile.level, synced == true and "on" or ("refused: " .. tostring(refused)))
    end
    call(S.SAVE_SET, S.OWNER, S.PENDING, string.format("%s|%d|%d", seq.key, n, replay and 1 or 0), 1)
    log("match", seq.key, "step", n, "tile", step.tile, "game", tile.game, "level", tile.level, "friendly", seq.friendly,
      replay and "(replay)" or "")
    local ok, refused = VRFW.match_start.start({friendly = seq.friendly, game = tile.game, difficulty = tile.difficulty,
      on_failed = function(reason)
        call(S.SAVE_SET, S.OWNER, S.PENDING, "", 1)
        warn("match", seq.key, n, "launch failed", tostring(reason))
        if opts.on_failed ~= nil then opts.on_failed(reason) end
      end})
    if not ok then
      call(S.SAVE_SET, S.OWNER, S.PENDING, "", 1)
      warn("match", seq.key, n, "launch refused", tostring(refused))
      return false
    end
    log("match", seq.key, "step", n, "started: the scene leaves for the match")
    return true
  end

  --- Advanced: The match a sequence started came back: its result moves the sequence on (a win, or any result of a
  --- `cleared_on_play` step; the chain tile gets the win and its rank) or keeps it on that match. Answers the sequence
  --- key and whether it moved on; nil when no sequence match was pending. Call it when the caller's screen opens.
  function S.returned()
    S.moved_on = nil
    local pending = VRFW.host.command(S.SAVE_GET, S.OWNER, S.PENDING, "")
    local key, n, replay = tostring(pending or ""):match("^(.*)|(%d+)|([01])$")
    if key == nil then return nil end
    call(S.SAVE_SET, S.OWNER, S.PENDING, "", 1)
    n, replay = tonumber(n), replay == "1"
    local seq = S.get(key)
    local step = seq ~= nil and seq.steps[n] or nil
    if step == nil or step.kind ~= "match" then
      log("pending match dropped", tostring(pending))
      return nil
    end
    local rank, goals_for, goals_against = VRFW.match_rank.last()
    local played = goals_for >= 0 and goals_against >= 0
    local won = played and goals_for > goals_against
    if won then
      local b, t = S.tile(seq, step)
      if b ~= nil then VRFW.chain.win(b, t, rank) end
    end
    local on = won or (played and step.cleared_on_play)
    log("result", key, "step", n, goals_for, goals_against, on and "goes on" or "replays the match")
    if on then set_next(seq, n + 1, replay) end
    S.moved_on = on and key or nil
    return key, on
  end

  --- Advanced: Plays sequence `key` from its next step in this save slot (a finished one: again from the start, its
  --- rewards not paid twice); call it from a coroutine. `opts.on_failed(reason)` runs when a started match launch is
  --- given up; `opts.on_cover(on)` around each run of movies and talks (S.talk); `opts.menu` = the caller's menu, whose input a
  --- movie's skip reads (VRFW.movie.play); `opts.end_black` = true: the screen stays black after the last movie or talk; `opts.claim_rewards` = true: a reward step only opens its
  --- chest, the caller pays it (VRFW.chain.pay). Answers "done" (every step played), "match" (a match started: the scene leaves; `returned` then plays
  --- on) or "stopped", why.
  function S.play(key, opts)
    opts = opts or {}
    local seq, why = S.get(key)
    if seq == nil then
      warn("play", key, "stopped:", why)
      return "stopped", why
    end
    local replay = next_step(seq, false) > #seq.steps
    -- a replay is played from its start each time the player picks it (its talks in order, then its match): it goes on
    -- from where it stands only right after its match came back won (`returned`); rewards are never paid on a replay
    local goes_on = S.moved_on == key
    S.moved_on = nil
    if replay and (next_step(seq, true) == 0 or not goes_on) then set_next(seq, 1, true) end
    local n = next_step(seq, replay)
    -- the movies and talks that lead into the next step belong to it: a sequence left there (a lost or quit match, a talk run cut
    -- short) resumes from the first of them, so its talks always play before its match (owner report 2026-11-20: a
    -- floor whose talks had played once went straight into its match)
    local resumed = n
    while n > 1 and seq.steps[n - 1] ~= nil and SCENES[seq.steps[n - 1].kind] do n = n - 1 end
    if not replay and not opts.claim_rewards then settle_rewards(seq, n) end
    if n ~= resumed then log("resume", key, "step", resumed, "from its talks at step", n) end
    log("play", key, "from step", n, "of", #seq.steps, replay and "(replay)" or "")
    -- talks in a row play under one cover: the caller's screen is hidden from the first talk to the step after the
    -- last, and the gap between two talks is black (the next talk fades in when it runs), never the screen
    local covered = false
    local function cover(on)
      if on == covered then return end
      covered = on
      if opts.on_cover ~= nil then opts.on_cover(on) end
    end
    while n <= #seq.steps do
      local step = seq.steps[n]
      log("step", n, "of", key, step.kind, step.talk or step.movie or step.tile)
      if SCENES[step.kind] then
        local more = seq.steps[n + 1] ~= nil and SCENES[seq.steps[n + 1].kind] == true
        local played
        if step.kind == "movie" then
          cover(true)
          played = VRFW.movie.play(step.movie, opts.menu)
        else
          played = S.talk(step.talk, function(on) if on then cover(true) end end)
        end
        if opts.end_black and not more then
          call(S.FADE, 1, 0)
          cover(false)
          goto stepped
        end
        if more and played then
          call(S.FADE, 1, 0)
        else
          if not more then call(S.FADE, 0, S.FADE_SECONDS) end
          cover(more)
        end
      elseif step.kind == "reward" then
        if not replay and not reward(seq, step, opts.claim_rewards) then return "stopped", "reward waits" end
      elseif step.kind == "match" then
        if match(seq, n, replay, opts) then return "match" end
        return "stopped", "match not started"
      end
      ::stepped::
      n = n + 1
      set_next(seq, n, replay)
    end
    if replay then set_next(seq, 0, true) end
    log("done", key, replay and "(replay)" or "")
    return "done"
  end
end
