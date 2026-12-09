-- lua_patch.scope: lazy

-- Super Victory Road, game side (docs/plans/mods/victoryroaddeluxe-super-victory-road.md), in every menu VM: the screen
-- (graft victoryroaddeluxe_super_victory_road: the level selector and a level's route), the root of the mode's own
-- scene, reads the levels' runs and plays their matches through these helpers. A run is the level's rivals, weakest first, then its boss, at one
-- difficulty; a win moves it on, any other result starts it again from the first match; a cleared run pays the
-- missions it meets once per save slot, in Challenge tokens. Progress: the slot's VictoryRoadDeluxe values
-- (VRFW.save, per save slot). The matches are tiles of the level's chain board (VRFW.chain).
-- Nothing runs at chunk load: it only defines functions.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.SuperVictoryRoad = VictoryRoadDeluxe.SuperVictoryRoad or {}
do
  local M = VictoryRoadDeluxe.SuperVictoryRoad
  M.MODE = "VictoryRoadDeluxe.super_victory_road"   -- Modes/SuperVictoryRoad/super_victory_road.toml
  M.OWNER = "VictoryRoadDeluxe"                       -- the save values' owner (VRFW.save)
  M.KEY = "super_victory_road.%s.%s"                  -- a level's save value: level id, then the value's name
  M.NO_SLOT = -1                                      -- the pending match's opener slot: no Chronicle node
  M.MISSION = {clear = "clear", conceded = "conceded_at_most", scored = "scored_at_least", boss = "boss_won_by"}
  -- what the last match did to its run (M.outcome, shown once by the screen)
  M.OUTCOME = {won = "won", cleared = "cleared", lost = "lost"}
  M.NODE = {cleared = "cleared", current = "current", locked = "locked"}
  -- the game parameter (kept across a reset) that names the level whose run the screen opens on when the team dock's
  -- Back comes back to it
  M.BACK_PARAM = "VictoryRoadDeluxe.super_victory_road.back_to_run"

  function M.log(...)
    VRFW.mode.logger("super_victory_road")(...)
  end

  function M.warn(...)
    VRFW.mode.logger("super_victory_road").warn(...)
  end

  local function List(value)
    return type(value) == "table" and value or {}
  end

  -- The levels, the difficulties, the coming levels, the screen's layout, the token item and the Challenge Shop's key
  -- (Scripts/super_victory_road.lua), read once per VM.
  function M.screen()
    if M.cache ~= nil then
      return M.cache
    end
    local got = VRFW.host.command(VRFW.commands.VICTORYROADDELUXE_SVR_SCREEN)
    if type(got) ~= "table" then
      M.warn("the levels could not be read: none")
      got = {}
    end
    M.cache = {levels = List(got.levels), difficulties = List(got.difficulties), upcoming = List(got.upcoming),
      layout = List(got.layout), token_item = tostring(got.token_item or ""), shop = tostring(got.shop or "")}
    return M.cache
  end

  -- the difficulty named `id`, or nil
  function M.difficulty(id)
    for _, d in ipairs(M.screen().difficulties) do
      if d.id == id then
        return d
      end
    end
    return nil
  end

  -- the Challenge token's item id (a key_id item: crc32 of its key), 0 when none is set
  function M.token_item()
    local key = M.screen().token_item
    return key ~= "" and VRFW.ids.unsigned(VRFW.crc32(key)) or 0
  end

  -- how many Challenge tokens the player holds
  function M.tokens_held()
    local item = M.token_item()
    if item == 0 then
      return 0
    end
    return tonumber(VRFW.host.command(VRFW.commands.GET_ITEM_NUM, item)) or 0
  end

  -- ---- progress (per save slot) -----------------------------------------------------------------------------------

  local function Save()
    return VRFW.save.open(M.OWNER)
  end

  local function Get(level, name, default)
    local s = Save()
    return s ~= nil and s.get(string.format(M.KEY, level.id, name), default) or default
  end

  local function Set(level, name, value)
    local s = Save()
    if s == nil then
      M.warn("no save handle: level", level.id, name, "not kept")
      return
    end
    s.set(string.format(M.KEY, level.id, name), value, true)
  end

  -- the run of `level`: next match (0 = no run), its difficulty, goals for and against so far
  function M.run(level)
    return {next = math.floor(tonumber(Get(level, "next", 0)) or 0), difficulty = tostring(Get(level, "difficulty", "")),
      scored = math.floor(tonumber(Get(level, "scored", 0)) or 0),
      conceded = math.floor(tonumber(Get(level, "conceded", 0)) or 0)}
  end

  local function SetRun(level, run)
    Set(level, "next", run.next)
    Set(level, "difficulty", run.difficulty)
    Set(level, "scored", run.scored)
    Set(level, "conceded", run.conceded)
  end

  -- the score match `k` of the run of `level` was won by: goals for, goals against; nil when the run has not won it
  function M.score(level, k)
    local f, a = tostring(Get(level, "score." .. k, "")):match("^(%d+)-(%d+)$")
    if f == nil then
      return nil
    end
    return tonumber(f), tonumber(a)
  end

  local function SetScore(level, k, goals_for, goals_against)
    Set(level, "score." .. k, goals_for ~= nil and string.format("%d-%d", goals_for, goals_against) or "")
  end

  -- a new, lost or ended run of `level` keeps no won score
  local function ClearScores(level)
    for k = 1, #M.order(level).matches do
      if M.score(level, k) ~= nil then
        SetScore(level, k, nil)
      end
    end
  end

  -- true once `level` was cleared at difficulty `id`
  function M.cleared(level, id)
    return (tonumber(Get(level, "cleared." .. id, 0)) or 0) ~= 0
  end

  -- true once mission `mission` of `level` was paid
  function M.paid(level, mission)
    return (tonumber(Get(level, "mission." .. mission.id, 0)) or 0) ~= 0
  end

  -- ---- the run's order ----------------------------------------------------------------------------------------------

  -- the 1-based index of the tile named `id` of board `b`; nil when the board has none
  local function TileOf(b, id)
    for t, tile in ipairs(b.tiles) do
      if tile.id == id then
        return t
      end
    end
    return nil
  end

  local function Match(b, t)
    local tile = b.tiles[t]
    return {t = t, id = tile.id, team = tile.team, emblem = tile.emblem, rival = tile.rival, level = tile.level,
      game = tile.game, difficulty = tile.difficulty}
  end

  -- every team the level's rivals name (each version), in rival order, with its board tile
  local function RivalTiles(level, b)
    local out = {}
    for _, rival in ipairs(level.rivals) do
      for _, id in ipairs(rival.tiles) do
        local t = TileOf(b, id)
        if t ~= nil and b.tiles[t].kind == "match" then
          out[#out + 1] = {rival = rival, t = t, team = b.tiles[t].team}
        else
          M.warn("level", level.id, "rival", rival.id, ": tile", id, "is no match tile of", level.chain)
        end
      end
    end
    return out
  end

  -- The run of `level` in play order: each rival's strongest version, weakest rival first (the strength of
  -- CMND_VICTORYROADDELUXE_SVR_STRENGTH; a tie keeps the declared order), then the boss tile. Also the boss team and
  -- every rival version's team (the boss's source teams). Read once per VM.
  function M.order(level)
    M.orders = M.orders or {}
    if M.orders[level.id] ~= nil then
      return M.orders[level.id]
    end
    local b = VRFW.chain.by_key(level.chain)
    local view = {board = b, matches = {}, sources = {}, boss_team = 0}
    M.orders[level.id] = view
    if b == nil then
      M.warn("level", level.id, "has no chain", level.chain)
      return view
    end
    local tiles = RivalTiles(level, b)
    local teams = {}
    for k, x in ipairs(tiles) do
      teams[k] = x.team
      view.sources[k] = x.team
    end
    local strengths = List(VRFW.host.command(VRFW.commands.VICTORYROADDELUXE_SVR_STRENGTH, table.unpack(teams)))
    local best = {}
    for k, x in ipairs(tiles) do
      local s = tonumber(strengths[k]) or 0
      local kept = best[x.rival.id]
      if kept == nil or s > kept.strength then
        best[x.rival.id] = {t = x.t, strength = s}
      end
    end
    local picks = {}
    for k, rival in ipairs(level.rivals) do
      if best[rival.id] ~= nil then
        picks[#picks + 1] = {t = best[rival.id].t, strength = best[rival.id].strength, k = k, id = rival.id}
      end
    end
    table.sort(picks, function(a, z)
      if a.strength ~= z.strength then
        return a.strength < z.strength
      end
      return a.k < z.k
    end)
    for _, p in ipairs(picks) do
      view.matches[#view.matches + 1] = Match(b, p.t)
      view.matches[#view.matches].strength = p.strength
      M.log("level", level.id, "match", #view.matches, p.id, "strength", string.format("%.1f", p.strength))
    end
    local boss = TileOf(b, level.boss_tile)
    if boss ~= nil and b.tiles[boss].kind == "match" then
      view.matches[#view.matches + 1] = Match(b, boss)
      view.matches[#view.matches].boss = true
      view.boss_team = b.tiles[boss].team
    else
      M.warn("level", level.id, "boss tile", level.boss_tile, "is no match tile of", level.chain)
    end
    return view
  end

  -- the rank of difficulty `id` (0 when unknown)
  local function Rank(id)
    local d = M.difficulty(id)
    return d ~= nil and d.rank or 0
  end

  -- the node state of match `k` of `level` (cleared, current or locked)
  function M.node(level, k)
    local next = M.run(level).next
    local current = math.max(1, next)
    if next > 0 and k < current then
      return M.NODE.cleared
    end
    return k == current and M.NODE.current or M.NODE.locked
  end

  -- true when match `k` of `level` shows its rival (crest and name): a match the run already won and its current one;
  -- the next ones (the boss too) stay hidden until the run reaches them
  function M.revealed(level, k)
    return M.node(level, k) ~= M.NODE.locked
  end

  -- ---- the level selector: what a level's row shows ------------------------------------------------------------------

  -- the run's progress of `level`: matches won so far in the run, matches of the level
  function M.progress(level)
    local next = M.run(level).next
    return math.max(0, next - 1), #M.order(level).matches
  end

  -- the highest-ranked difficulty `level` was cleared on (its record), or nil
  function M.best(level)
    local best = nil
    for _, d in ipairs(M.screen().difficulties) do
      if M.cleared(level, d.id) and (best == nil or d.rank > best.rank) then
        best = d
      end
    end
    return best
  end

  -- the rival level of `level`: the highest level of its matches
  function M.rival_level(level)
    local most = 0
    for _, match in ipairs(M.order(level).matches) do
      most = math.max(most, tonumber(match.level) or 0)
    end
    return most
  end

  -- the Challenge tokens the missions of `level` pay: already paid, in all
  function M.rewards(level)
    local paid, total = 0, 0
    for _, mission in ipairs(level.missions) do
      total = total + mission.tokens
      if M.paid(level, mission) then
        paid = paid + mission.tokens
      end
    end
    return paid, total
  end

  -- The captain card of each level's boss team, by level id (0 = none), asked once per VM for every level at once
  -- (CMND_VICTORYROADDELUXE_SVR_CAPTAINS).
  function M.captain(level)
    if M.captains == nil then
      M.captains = {}
      local levels, teams = M.screen().levels, {}
      for i, l in ipairs(levels) do
        teams[i] = M.order(l).boss_team or 0
      end
      local got = List(VRFW.host.command(VRFW.commands.VICTORYROADDELUXE_SVR_CAPTAINS, table.unpack(teams)))
      for i, l in ipairs(levels) do
        M.captains[l.id] = math.floor(tonumber(got[i]) or 0)
        M.log("level", l.id, "boss captain", string.format("0x%08X", VRFW.ids.unsigned(M.captains[l.id])))
      end
    end
    return M.captains[level.id] or 0
  end

  -- The captain card of each match team of `level`, in run order (0 = none), asked once per VM and level
  -- (CMND_VICTORYROADDELUXE_SVR_CAPTAINS): the rival half of the VS poster.
  function M.rival_captains(level)
    M.rival_cards = M.rival_cards or {}
    if M.rival_cards[level.id] == nil then
      local teams = {}
      for k, match in ipairs(M.order(level).matches) do
        teams[k] = match.team or 0
      end
      local got = List(VRFW.host.command(VRFW.commands.VICTORYROADDELUXE_SVR_CAPTAINS, table.unpack(teams)))
      local cards = {}
      for k = 1, #teams do
        cards[k] = math.floor(tonumber(got[k]) or 0)
      end
      M.rival_cards[level.id] = cards
    end
    return M.rival_cards[level.id]
  end

  -- The rival card of each match of `level`, in run order: { element, keys = { card... } } (the `count` best starters;
  -- CMND_VICTORYROADDELUXE_SVR_DOSSIER), asked once per VM and level.
  function M.dossier(level, count)
    M.dossiers = M.dossiers or {}
    if M.dossiers[level.id] == nil then
      local teams = {}
      for k, match in ipairs(M.order(level).matches) do
        teams[k] = match.team or 0
      end
      local got = List(VRFW.host.command(VRFW.commands.VICTORYROADDELUXE_SVR_DOSSIER, count, table.unpack(teams)))
      local out = {}
      for k = 1, #teams do
        local d = List(got[k])
        out[k] = {element = math.floor(tonumber(d.element) or 0), keys = List(d.keys)}
      end
      M.dossiers[level.id] = out
    end
    return M.dossiers[level.id]
  end

  -- The player's own side of the VS poster: the active 11-a-side team's { captain = card, captain_handle, name,
  -- crest = emblem key, uniform } (VRFW.team.active; a team set the game does not answer gives nil). Asked again on every call: the team
  -- dock may change it.
  function M.own()
    local team = VRFW.team.active(0)
    if team == nil then
      return nil
    end
    local crest = ""
    if team.emblem ~= nil then
      crest = tostring(VRFW.host.command(VRFW.commands.VRFW_EMBLEM_KEY, team.emblem) or "")
    end
    return {captain = team.captain or 0, captain_handle = team.captain_handle, name = team.name or "", crest = crest,
      uniform = team.uniform}
  end

  -- What the run of `level` has done for `mission`: { done = paid before, now, target, failed = the run can no
  -- longer meet it (or runs below its difficulty) }. `now` counts the run's matches won, its goals, or the boss margin
  -- the mission needs (0 until the boss is won).
  function M.mission_progress(level, mission)
    local run = M.run(level)
    local out = {done = M.paid(level, mission), now = 0, target = mission.value or 0, failed = false}
    if run.next > 0 and mission.difficulty ~= "" and Rank(run.difficulty) < Rank(mission.difficulty) then
      out.failed = true
    end
    if mission.kind == M.MISSION.clear then
      out.now, out.target = math.max(0, run.next - 1), #M.order(level).matches
    elseif mission.kind == M.MISSION.conceded then
      out.now = run.conceded
      out.failed = out.failed or run.conceded > mission.value
    elseif mission.kind == M.MISSION.scored then
      out.now = run.scored
    end
    return out
  end

  -- the screen leaves for the team dock from the run of `level`: its Back opens that run again
  function M.mark_back(level)
    VRFW.param.set(M.BACK_PARAM, level.id)
  end

  -- the level id the screen opens the run of (the team dock's Back), nil when none; read once
  function M.take_back()
    local id = VRFW.param.take(M.BACK_PARAM)
    return type(id) == "string" and id ~= "" and id or nil
  end

  -- ---- a run's start, its matches and its result -------------------------------------------------------------------

  -- starts a run of `level` at difficulty `id` (from its first match)
  function M.start_run(level, id)
    ClearScores(level)
    SetRun(level, {next = 1, difficulty = id, scored = 0, conceded = 0})
    M.log("level", level.id, "run starts at", id)
  end

  -- gives the run of `level` up (the next Accept asks for a difficulty again)
  function M.abandon(level)
    ClearScores(level)
    SetRun(level, {next = 0, difficulty = "", scored = 0, conceded = 0})
    M.log("level", level.id, "run given up")
  end

  -- does a cleared `run` (with the boss won by `margin`) meet `mission`
  local function Meets(mission, run, margin)
    if mission.difficulty ~= "" and Rank(run.difficulty) < Rank(mission.difficulty) then
      return false
    end
    if mission.kind == M.MISSION.clear then
      return true
    elseif mission.kind == M.MISSION.conceded then
      return run.conceded <= mission.value
    elseif mission.kind == M.MISSION.scored then
      return run.scored >= mission.value
    elseif mission.kind == M.MISSION.boss then
      return margin >= mission.value
    end
    M.warn("mission", mission.id, "has an unknown kind", mission.kind)
    return false
  end

  -- pays every mission of `level` the cleared `run` meets and was not paid yet; answers the paid missions
  local function Settle(level, run, margin)
    Set(level, "cleared." .. run.difficulty, 1)
    local item, paid = M.token_item(), {}
    for _, mission in ipairs(level.missions) do
      if not M.paid(level, mission) and Meets(mission, run, margin) then
        if item ~= 0 then
          pcall(funcLuaCommand, VRFW.commands.ADD_ITEM_ONLY, item, mission.tokens)
        end
        Set(level, "mission." .. mission.id, 1)
        paid[#paid + 1] = mission
        M.log("level", level.id, "mission", mission.id, "paid", mission.tokens, "token(s)")
      end
    end
    return paid
  end

  -- the match the screen started came back: a win moves the run on (its last match clears it and pays the
  -- missions), any other result starts it again from the first match; a match left before its result plays again
  local function Record()
    local key, t = VRFW.chain.pending()
    if key == nil then
      return
    end
    for _, level in ipairs(M.screen().levels) do
      if level.chain == key then
        VRFW.chain.clear_pending()
        local run, view = M.run(level), M.order(level)
        local match = view.matches[run.next]
        if match == nil or match.t ~= t then
          M.log("pending dropped", key, t, "run at", run.next)
          return
        end
        local _, goals_for, goals_against = VRFW.match_rank.last()
        if goals_for < 0 or goals_against < 0 then
          M.log("level", level.id, "match", run.next, "left before its result: played again")
          return
        end
        if goals_for <= goals_against then
          M.log("level", level.id, "match", run.next, "lost", goals_for, goals_against, ": the run starts again")
          ClearScores(level)
          SetRun(level, {next = 1, difficulty = run.difficulty, scored = 0, conceded = 0})
          M.outcome = {kind = M.OUTCOME.lost, level = level.id}
          return
        end
        run.scored, run.conceded = run.scored + goals_for, run.conceded + goals_against
        SetScore(level, run.next, goals_for, goals_against)
        if run.next < #view.matches then
          run.next = run.next + 1
          SetRun(level, run)
          M.outcome = {kind = M.OUTCOME.won, level = level.id}
          M.log("level", level.id, "match won", goals_for, goals_against, "next", run.next)
          return
        end
        local paid = Settle(level, run, goals_for - goals_against)
        M.outcome = {kind = M.OUTCOME.cleared, level = level.id, difficulty = run.difficulty, paid = paid}
        M.log("level", level.id, "cleared at", run.difficulty, "scored", run.scored, "conceded", run.conceded)
        M.abandon(level)
        return
      end
    end
  end

  -- The screen opens: the boss teams get their own rows back and the match that came back is recorded.
  function M.enter()
    M.outcome = nil
    for _, level in ipairs(M.screen().levels) do
      local team = M.order(level).boss_team
      if (team or 0) ~= 0 then
        pcall(funcLuaCommand, VRFW.commands.VRFW_TEAM_ROSTER_RESTORE, team)
      end
    end
    Record()
  end

  -- the boss team of `level` takes the best players of its rivals' teams for its next match
  local function ArmBoss(view)
    local pairs_out = List(VRFW.host.command(VRFW.commands.VICTORYROADDELUXE_SVR_BOSS, view.boss_team,
      table.unpack(view.sources)))
    if #pairs_out == 0 then
      M.warn("boss team has no roster from its sources: it plays its own rows")
      return
    end
    local ok, why = VRFW.host.command(VRFW.commands.VRFW_TEAM_ROSTER, view.boss_team, table.unpack(pairs_out))
    M.log("boss roster", #pairs_out / 2, "row(s):", tostring(ok), tostring(why))
  end

  -- Starts the run's next match of `level` (the screen is the root of the mode's scene, which the match's way back opens
  -- again); a team that does not meet the squad rule gets the challenge's refusal. Answers "match" when the start went
  -- ahead, else "stopped", why. Call it from a coroutine.
  function M.play(level, on_failed)
    local run, view = M.run(level), M.order(level)
    local match, d = view.matches[run.next], M.difficulty(run.difficulty)
    if match == nil or d == nil or (match.game or 0) == 0 then
      M.warn("play: level", level.id, "has no match", run.next, "at", run.difficulty)
      return "stopped", "no match"
    end
    if not VRFW.match_challenge.gate(match.game, 0, match.difficulty, false) then
      return "stopped", "squad rule"
    end
    if match.boss then
      ArmBoss(view)
    end
    M.log("launch", level.id, "match", run.next, match.id, "game", match.game, "friendly", d.friendly)
    local ok, why = VRFW.mode.start_board_match(view.board, match.t, M.NO_SLOT, {friendly = d.friendly,
      game = match.game, difficulty = match.difficulty}, on_failed, M.warn)
    if not ok then
      return "stopped", tostring(why)
    end
    return "match"
  end
end
