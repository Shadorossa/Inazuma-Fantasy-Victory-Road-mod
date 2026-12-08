-- The talks of the walkable Training Field ([[VRFW.Menu.ScenePeopleSource]] talk of Menus/Scenes/training_field_walk.toml),
-- run by the field HUD in a coroutine.
-- * The receptionist (a Football Museum robot): the entry fee as the pixel-art field's robot asks it
--   (Menus/training_field GuardBody): «Pay N Passion Points to train?», the points checked and charged, the visit marked
--   paid (CMND_..._TRAINING_FIELD_PAY); once paid he asks nothing more this visit.
-- * The entrance door (a touch point): with the visit paid, it opens: a fade out and the jump to the arrival point
--   inside the north door of the level's first room (the room answer's walk_room; the map jump the room's north door
--   way in names); not paid, it stays closed and a notice sends the walker to the receptionist.
-- * The room's rival: the match question, then the level's 5v5 friendly as the pixel-art field starts it (StartMatch):
--   the visit's rival team (the one whose number 10 stands on the mat) at the level's rival level, the pachanga team
--   (chosen in «Team Roster»), on «Campo Centella» (the friendly row's stadium). The friendly returns to the title,
--   which walks back in, and while the room still loads under black it goes on to the Chronicle board
--   (CMND_..._TRAINING_FIELD_WALK_BACK, VictoryRoadDeluxe.TrainingWalkLeave), as the pixel-art field's match returns
--   to the board; No closes the question and the walker walks on. The match counts as the pixel-art field's
--   (TouchStep): the room's cell is kept as the spot and the fight kind (the room's rival, else a friendly) is
--   declared before the start, so Scripts/training_field.lua's match result marks the same room / final / scout.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}

if VRFW.host ~= nil and VictoryRoadDeluxe.TrainingWalk == nil then
  local S = {
    ROOM = VRFW.commands.VICTORYROADDELUXE_TRAINING_FIELD_ROOM,   -- (room id) -> the room's table
    TEAM_LEVEL = VRFW.commands.VRFW_TEAM_LEVEL,                    -- (team, game, difficulty, level) -> ok, why
    MAP_JUMP = VRFW.commands.RESERVE_MAP_JUMP,                     -- (map, layout point, …): a field map jump
    RIVAL = VictoryRoadDeluxe.TrainingWalkIds.RIVAL,
    RECEPTION = VictoryRoadDeluxe.TrainingWalkIds.RECEPTION,
    DOOR = VictoryRoadDeluxe.TrainingWalkIds.DOOR,
    -- the door's way: the level's first room (the room answer's walk_room) and its arrival point from the reception
    -- (walk_reception), the retail way-in point PS_<from>_to_<to>__<n> of the room's north door, door n 1
    -- (docs/formats/map-jumps.md; the rooms' doors: the scratch repo's research/scripts/vrd_training_room_build.py)
    WAY_IN = "PS_%s_to_%s__%d",
    WAY_IN_DOOR = 1,
    PAY = VRFW.commands.VICTORYROADDELUXE_TRAINING_FIELD_PAY,     -- Marks the visit paid (answers true).
    SPOT = VRFW.commands.VICTORYROADDELUXE_TRAINING_FIELD_SPOT,   -- Keeps the walker's spot: cell, x, y, direction.
    FIGHT = VRFW.commands.VICTORYROADDELUXE_TRAINING_FIELD_FIGHT, -- Declares the kind of the next match.
    FIGHT_DEFAULT = "friendly",                                    -- The kind of a room whose rival is beaten already.
    WALK_BACK = VRFW.commands.VICTORYROADDELUXE_TRAINING_FIELD_WALK_BACK, -- Arms (1) or takes the way back after the match.
    PAY_TRIES = 300,                                               -- The frames the pay command is waited for before the talk gives up.
    FRIENDLY = "training_field_walk_friendly",                     -- Features/Friendlies/training_field.toml
    FRIENDLY_TEAM = "training_field_walk_friendly_active_team",
    QUESTION = VRFW.crc32("VictoryRoadDeluxe.TrainingFieldMatchQuestion"),
    DOOR_CLOSED = VRFW.crc32("VictoryRoadDeluxe.TrainingFieldDoorClosed"),   -- «The door is closed. Talk to the receptionist first.»
    GUARD_QUESTION = VRFW.crc32("VictoryRoadDeluxe.TrainingFieldGuardQuestion"),   -- «Pay {1} {2} to train?»
    GUARD_NO_POINTS = VRFW.crc32("VictoryRoadDeluxe.TrainingFieldGuardNoPoints"),  -- «You need {1} {2} to train.»
    GUARD_CURRENCY = VRFW.crc32("VictoryRoadDeluxe.TrainingFieldGuardCurrency"),
  }
  --- Namespace: the walkable rooms of the Training Field part.
  VictoryRoadDeluxe.TrainingWalk = S

  function S.log(...)
    VRFW.host.command(VRFW.commands.VRFW_LOG, "VictoryRoadDeluxe training field walk", ...)
  end

  -- The rival level: the user's active team level, kept within the chosen level's range (as the pixel-art field).
  local function rival_level(room)
    local level = 1
    if type(VRFW.recruit) == "table" and type(VRFW.recruit.team_level) == "function" then
      local ok, v = pcall(VRFW.recruit.team_level)
      if ok and type(v) == "number" then level = v end
    end
    return math.max(room.level_min or 1, math.min(room.level_max or level, level))
  end

  --- Declares the match to the progress as the pixel-art field's TouchStep does; true when both are kept.
  function S.declare(room)
    return VRFW.host.command(S.SPOT, room.cell, 0, 0, 0) == true
      and VRFW.host.command(S.FIGHT, room.rival or S.FIGHT_DEFAULT) == true
  end

  --- Starts the level's 5v5 friendly against the visit's rival team; returns started, why.
  function S.play(room)
    local rows = type(room.match) == "table" and room.match or {}
    local team = room.walk_team
    if type(team) ~= "number" or team == 0 or VRFW.match_start == nil or VRFW.match_start.start == nil then
      return false, "no rival team (game " .. tostring(room.walk_game) .. ")"
    end
    local game, difficulty = VRFW.crc32(rows.friendly_game or ""), rows.difficulty or 1
    local level = rival_level(room)
    local done, why = VRFW.host.command(S.TEAM_LEVEL, team, game, difficulty, level)
    S.log("rival team", team, "of", tostring(room.walk_game), "level", level, tostring(done), tostring(why))
    return VRFW.match_start.start{
      friendly = S.FRIENDLY, game = game, difficulty = difficulty, rival = team,
      set = function() return VRFW.match_start.pachanga_team(S.FRIENDLY_TEAM) end,
      overrides = { { "teams.rival.team", team } }, black = false,
      on_failed = function(r)
        VRFW.host.command(S.WALK_BACK, 0)
        S.log("match start failed", tostring(r))
      end,
    }
  end

  local function text(id)
    return VRFW.host.text(id)
  end

  --- The receptionist's fee (the pixel-art field's GuardBody); true when the visit is paid.
  function S.reception(room)
    local entry = type(room.entry) == "table" and room.entry or nil
    if entry == nil or room.paid == true then
      S.log("reception:", entry == nil and "no entry fee declared" or "already paid this visit")
      return true
    end
    local item, price, currency = VRFW.crc32(tostring(entry.item)), VRFW.recruit.price(tonumber(entry.price) or 0), text(S.GUARD_CURRENCY)
    if VRFW.question.ask(VRFW.text_fold.fill_template(text(S.GUARD_QUESTION), price, currency)) ~= true then return false end
    if VRFW.recruit.items(item) < price then
      S.log("reception: not enough", tostring(entry.item))
      VRFW.question.notice(VRFW.text_fold.fill_template(text(S.GUARD_NO_POINTS), price, currency))
      return false
    end
    local tries = 0
    while VRFW.host.command(S.PAY) ~= true and tries < S.PAY_TRIES do
      tries = tries + 1
      coroutine.yield()
    end
    local charged = tries < S.PAY_TRIES and VRFW.recruit.charge(item, price) == true
    S.log("reception:", charged and "paid" or "the payment did not go through", price, tostring(entry.item))
    return charged
  end

  --- The entrance door: with the visit paid it opens (fade, jump to the level's first room); not paid, a notice sends
  --- the walker to the receptionist.
  function S.door(room)
    if type(room.entry) == "table" and room.paid ~= true then
      S.log("door: closed, the visit is not paid")
      VRFW.question.notice(text(S.DOOR_CLOSED))
      return
    end
    local from, to = room.walk_reception, room.walk_room
    if type(from) ~= "string" or type(to) ~= "string" then
      VRFW.logger.new("TrainingField").warn("door: level " .. tostring(room.level) .. " has no walkable first room")
      return
    end
    VRFW.reset.fade(true)
    VRFW.reset.wait_fade()
    local point = string.format(S.WAY_IN, from, to, S.WAY_IN_DOOR)
    local ok = VRFW.host.command(S.MAP_JUMP, VRFW.crc32(to), VRFW.crc32(point), false, true)
    S.log("door: map jump to", to, point, tostring(ok))
  end

  --- The talk to one of the scene's people (the people source's talk). Call: in a coroutine of the field HUD's frames.
  function S.talk(key)
    key = tostring(key)
    if key ~= S.RIVAL and key ~= S.RECEPTION and key ~= S.DOOR then return end
    local room = VRFW.host.command(S.ROOM, "")
    if type(room) ~= "table" or VRFW.question == nil then
      S.log("talk: the training field is not readable")
      return
    end
    if key == S.RECEPTION then
      S.reception(room)
    elseif key == S.DOOR then
      S.door(room)
    elseif VRFW.question.ask(text(S.QUESTION)) == true then
      if not S.declare(room) then S.log("the match was not declared to the progress") end
      local ok, why = S.play(room)
      if ok == true then VRFW.host.command(S.WALK_BACK, 1) end
      S.log("play", tostring(ok), tostring(why))
    end
  end

  -- After the room's match: on the first frame of this field HUD while the room loads under the scene's black cover
  -- (or, failing that, its first walking frame) the armed way back is taken and the walk goes on to the Chronicle board
  -- (one look per map load; the leave runs in these frames).
  -- stale: the menu scene's state changed since this HUD last asked (VRFW.menu_scene.on_state, fed by the scenes'
  -- script at each change); true at the HUD's first frame, so the state is asked once per change, never per frame.
  local back = { looked = false, co = nil, stale = true, listening = false }
  local function listen()
    if back.listening then return end
    back.listening = true
    local scene = VRFW.menu_scene
    if scene == nil or type(scene.on_state) ~= "function"
        or not scene.on_state("VictoryRoadDeluxe.TrainingWalk.back", function() back.stale = true end) then
      VRFW.logger.new("TrainingField").warn("after the match: no menu scene state news reaches this HUD: the way back is not watched")
    end
  end
  local function back_step()
    if back.co ~= nil then
      if coroutine.status(back.co) == "dead" then return end
      local ok, err = coroutine.resume(back.co)
      if not ok then
        VRFW.logger.new("TrainingField").warn("after the match: the way back to the board failed:", tostring(err))
        back.co = nil
      end
      return
    end
    if back.looked then return end
    listen()
    if not back.stale then return end
    back.stale = false
    local state = VictoryRoadDeluxe.TrainingWalkLeave.state()
    if state ~= "loading" and state ~= "walking" then return end
    back.looked = true
    if VRFW.host.command(S.WALK_BACK) == true then
      back.co = coroutine.create(function()
        VictoryRoadDeluxe.TrainingWalkLeave.run("after the room's match (" .. state .. ")", true)
      end)
    end
  end

  -- frame-calls: the scene state is asked only after it changed (one look per change until the training field is
  -- loading or walking); then the way-back coroutine runs while armed
  VRFW.host.wrap("PostStep", function(post)
    return function(...)
      local r = table.pack(post(...))
      local ok, err = pcall(back_step)
      if not ok then S.log("after the match: step failed", tostring(err)) end
      return table.unpack(r, 1, r.n)
    end
  end, { id = "VictoryRoadDeluxe.TrainingWalk.PostStep" })
end
