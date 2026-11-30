INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")

local MENU_NAME = "training_field_menu"
-- The anchor row and the Start sound: their crc32 is read in OnInit, as VRFW exists only once the patch files ran.
local L_ANCHOR, SND_OPEN
local ANCHOR = { TEXTS = { 931545948 --[[`_text_list01_on`]], 3705682548 --[[_text_list01_off]] }, CURSOR = 3313461902,
  MESHES = { 376662541, 3232607807, 1712955010, 3292070381, 3025401186, 486732393, 1516082254 } }
local C = { CTRL = 3518307824, LIST_NUM = 3252599449, FOCUS_SET = 3466097042, ATTACH_TRACE = 1774843228,
  POS = 1389957207, MESH_VISIBLE = 3405944500, ALPHA = 4231609516, SET_TEXT = 1083631230, VISIBLE = 711242136,
  LOG = 519897777, SND = 3073642526, TEAM_RIVAL = 2204933160 --[[(game, difficulty) -> has, rival team]] }
local SND_BACK, SND_BUZZER = 202039849, 2086672038
local START_MENU = 1375561738
local CMD = { SND_PLAY = 1917805374, OPEN_MENU = 433545986 --[[CMND_OPEN_MENU_OBJECT]] }
local PAUSE_MENU = 3653404168           -- kizuna_town_mainmenu, the Chronicle map's Start menu
local PAUSE_CLOSED, PAUSE_LEAVE = "VictoryRoadDeluxe.TrainingFieldMainMenuClosed", "VictoryRoadDeluxe.TrainingFieldPauseLeave"
local QUESTION = "VictoryRoadDeluxe.TrainingFieldMatchQuestion"   -- text row: "play this match?"
local GUARD_QUESTION = "VictoryRoadDeluxe.TrainingFieldGuardQuestion"
local GUARD_NO_POINTS = "VictoryRoadDeluxe.TrainingFieldGuardNoPoints"
local GUARD_CURRENCY = "VictoryRoadDeluxe.TrainingFieldGuardCurrency"
local INTERACT_PAD, INTERACT_VK = 0x4000, 0x0D   -- the confirm button and Enter
local RIDE_BOARD_WAIT = 30                         -- frames on the cart before it moves
local PAY_TRIES, TALK_PAUSE = 300, 20             -- frames a command is waited for; frames before another talk
local SCREEN_W, SCREEN_H = 1920, 1080
local FADE_LIMIT = 600
-- the walk's devices (vr_sigs::input masks, Windows virtual keys, left stick past half tilt)
local PAD = { UP = 0x10, RIGHT = 0x20, DOWN = 0x40, LEFT = 0x80 }
local KEYS = { UP = { 0x26, 0x57 }, RIGHT = { 0x27, 0x44 }, DOWN = { 0x28, 0x53 }, LEFT = { 0x25, 0x41 } }
local STICK_X, STICK_Y, STICK_ON = 0, 1, 0.5

local S = {}
local Pool

local function M(...)
  return VRFW.host.menu_command(...)
end

local function Log(...)
  VRFW.host.command(C.LOG, "TrainingField", ...)
end

local function Crc(text)
  return VRFW.ids.crc32(text)
end

local function Command(name, ...)
  return VRFW.host.command(Crc(name), ...)
end

local function Blocked(room, x, y)
  for _, door in ipairs(room.door or {}) do
    local r = door.lane
    if door.state ~= "open" and r ~= nil and x >= r[1] and x < r[3] and y >= r[2] and y < r[4] then return true end
  end
  local tile = room.tile
  local row = room.grid[math.floor(y / tile) + 1]
  if row == nil then return true end
  local column = math.floor(x / tile) + 1
  if column < 1 or column > #row then return true end
  return row:sub(column, column) == "#"
end

local function Cycle(room, role, name, direction)
  local key = role .. ":" .. name .. ":" .. direction
  S.cycles = S.cycles or {}
  local found = S.cycles[key]
  if found == nil then
    found = false
    for _, c in ipairs(room.cycle or {}) do
      if c.role == role and c.name == name and c.direction == direction then
        local total = 0
        for _, f in ipairs(c.frames) do total = total + f[2] end
        found = { frames = c.frames, total = total }
        break
      end
    end
    S.cycles[key] = found
  end
  return found or nil
end

local function CellOf(cycle, tick)
  local left = tick % cycle.total
  for _, f in ipairs(cycle.frames) do
    if left < f[2] then return f[1] end
    left = left - f[2]
  end
  return cycle.frames[1][1]
end

local function CameraAxis(cam, at, view, size, dead)
  if at > cam + view / 2 + dead then
    cam = at - dead - view / 2
  elseif at < cam + view / 2 - dead then
    cam = at + dead - view / 2
  end
  if size <= view then return (size - view) / 2 end
  return math.max(0, math.min(size - view, cam))
end

local function Follow(room)
  S.cam_x = CameraAxis(S.cam_x, S.x, SCREEN_W, room.size[1], room.camera_dead_zone)
  S.cam_y = CameraAxis(S.cam_y, S.y, SCREEN_H, room.size[2], room.camera_dead_zone)
end

local function DrawWalker(room, role, name, direction, x, y, raise, no_shadow)
  local cycle = Cycle(room, role, name, direction)
  if cycle == nil then return end
  local box, foot = room.box, room.foot
  local left, top = math.floor(x - S.view_x - box / 2 + 0.5), math.floor(y - S.view_y - foot + 0.5)
  if not no_shadow then Pool.quad(S.L_WALKER, room.walker_texture, room.shadow_sprite, left, top, box, box, { raise = 0 }) end
  local sprite = string.format("training_field_%s_c%02d", role, CellOf(cycle, S.frame))
  Pool.quad(S.L_WALKER, room.walker_texture, sprite, left, top, box, box, { raise = raise })
end

local function Draw()
  local room = S.room
  Pool.waiting = false
  Pool.begin()
  S.view_x, S.view_y = math.floor(S.cam_x + 0.5), math.floor(S.cam_y + 0.5)
  local drawn = true
  for _, tile in ipairs(room.picture or {}) do
    local r = tile.rect
    local x, y = r[1] - S.view_x, r[2] - S.view_y
    if x < SCREEN_W and y < SCREEN_H and x + r[3] > 0 and y + r[4] > 0 then
      if Pool.quad(S.L_ROOM, tile.texture, tile.sprite, x, y, r[3], r[4]) == nil then drawn = false end
    else
      Pool.tex_ready(tile.texture)
    end
  end
  for _, door in ipairs(room.door or {}) do
    local r = door.lane
    if door.state ~= "open" and r ~= nil and door.gate_sprite ~= nil then
      Pool.quad(S.L_GATE, room.gate_texture, door.gate_sprite, r[1] - S.view_x, r[2] - S.view_y, r[3] - r[1], r[4] - r[2])
    end
  end
  local other = room.rival_at or room.guard_at   -- a room shows its rival or the reception its robot
  local behind = other == nil or other[2] <= S.y
  if other ~= nil then
    DrawWalker(room, "rival", "idle", 4, other[1], other[2], behind and 1 or 2)
  end
  local seat = S.riding and room.cart_seat or 0
  DrawWalker(room, "player", S.moving and "walk" or "idle", S.direction, S.x, S.y - seat, behind and 2 or 1, S.riding)
  if room.cart_at ~= nil then
    local x, y = S.riding and S.x or room.cart_at[1], S.riding and S.y or room.cart_at[2]
    Pool.quad(S.L_WALKER, room.gate_texture, room.cart_sprite, math.floor(x - room.cart_pivot[1] - S.view_x + 0.5),
      math.floor(y - room.cart_pivot[2] - S.view_y + 0.5), room.cart_size[1], room.cart_size[2], { raise = 0 })
  end
  Pool.finish()
  return drawn
end

local function Held(name)
  local mask = PAD[name]
  if S.pad ~= nil and math.floor(S.pad / mask) % 2 == 1 then return true end
  for _, vk in ipairs(KEYS[name]) do
    local on = VRFW.host.command(VRFW.ids.crc32("CMND_VRFW_INPUT_KEY"), vk)
    local ok = on ~= nil
    if ok and on == true then return true end
  end
  return false
end

local function ReadMove()
  local pad, pressed = VRFW.host.command(VRFW.ids.crc32("CMND_VRFW_INPUT_PAD"))
  local ok = pad ~= nil
  S.pad = (ok and type(pad) == "number" and pad >= 0) and pad or nil
  S.pressed = (S.pad ~= nil and type(pressed) == "number" and pressed >= 0) and pressed or nil
  local dx, dy = 0, 0
  if Held("LEFT") then dx = dx - 1 end
  if Held("RIGHT") then dx = dx + 1 end
  if Held("UP") then dy = dy - 1 end
  if Held("DOWN") then dy = dy + 1 end
  local sx = VRFW.host.command(Crc("CMND_GET_ANALOG_VALUE"), STICK_X)
  local okx = sx ~= nil
  local sy = VRFW.host.command(Crc("CMND_GET_ANALOG_VALUE"), STICK_Y)
  local oky = sy ~= nil
  if dx == 0 and okx and type(sx) == "number" and math.abs(sx) >= STICK_ON then dx = sx > 0 and 1 or -1 end
  if dy == 0 and oky and type(sy) == "number" and math.abs(sy) >= STICK_ON then dy = sy > 0 and -1 or 1 end   -- y > 0 = up
  return dx, dy
end

local function DirectionOf(dx, dy)
  local step = math.floor(math.atan2(dx, -dy) / (math.pi / 4) + 0.5)
  return step % 8
end

local function InReach(room)
  if room.rival_at == nil then return false end
  local dx, dy = S.x - room.rival_at[1], S.y - room.rival_at[2]
  return math.sqrt(dx * dx + dy * dy) <= room.touch_distance
end

local function RivalLevel(room)
  local level = 1
  if type(VRFW.recruit) == "table" and type(VRFW.recruit.team_level) == "function" then
    local ok, v = pcall(VRFW.recruit.team_level)
    if ok and type(v) == "number" then level = v end
  end
  return math.max(room.level_min or 1, math.min(room.level_max, level))
end

local function RivalGame(room)
  if room.rival == "final" and type(room.final_game) == "string" then return room.final_game end
  local games = room.rival_games
  if type(games) == "table" and #games > 0 then
    local ok, k = pcall(math.random, 1, #games)
    return games[ok and k or 1]
  end
  return nil
end

local function StartMatch()
  local room = S.room
  local rows = type(room.match) == "table" and room.match or {}
  local final = room.rival == "final"
  local source = RivalGame(room)
  local difficulty = rows.difficulty or 1
  local game = Crc((final and rows.final_game or rows.friendly_game) or "")
  local ok, has, team = false, nil, nil
  if source ~= nil then
    has, team = VRFW.host.command(C.TEAM_RIVAL, Crc(source), 1)
    ok = has ~= nil
  end
  if not (ok and has == true and type(team) == "number" and team ~= 0) then
    Log("rival team not read of", tostring(source))
    S.mode, S.touched = "walk", true
    VRFW.host.command(C.SND, SND_BUZZER)
    return
  end
  local level = RivalLevel(room)
  local done, why = VRFW.host.command(VRFW.ids.crc32("CMND_VRFW_TEAM_LEVEL"), team, game, difficulty, level)
  local okl = done ~= nil
  Log("rival team", team, "of", source, "level", level, tostring(okl and done), tostring(why))
  S.mode = "match"
  local set = nil
  if not final then
    set = function() return VRFW.match_start.pachanga_team(rows.friendly_active_team) end
  end
  local started, reason = VRFW.match_start.start{
    friendly = final and rows.final or rows.friendly, game = game, difficulty = difficulty, play_mode = 1,
    rival = team, overrides = { { "teams.rival.team", team } }, set = set, black = false, resume = 1,
    on_failed = function(r)
      Log("match start failed", tostring(r))
      S.mode, S.touched = "walk", true
      VRFW.host.command(C.SND, SND_BUZZER)
    end,
  }
  Log("match start", tostring(started), tostring(reason), room.rival, "team", team, "level", level)
  if started ~= true then
    S.mode, S.touched = "walk", true
    VRFW.host.command(C.SND, SND_BUZZER)
  end
end

local function TouchStep()
  if Command("CMND_VICTORYROADDELUXE_TRAINING_FIELD_SPOT", S.room.cell, S.x, S.y, S.direction) == true
      and Command("CMND_VICTORYROADDELUXE_TRAINING_FIELD_FIGHT", S.room.rival) == true then
    StartMatch()
    return
  end
  S.spot_tries = S.spot_tries + 1
  if S.spot_tries == 300 then Log("the spot was not answered in 300 frames") end
end

local function LeaveBody()
  Log("leave")
  VRFW.host.command(VRFW.commands.FADE, 1, 0.3)
  for _ = 1, 20 do coroutine.yield() end
  Command("CMND_VICTORYROADDELUXE_TRAINING_FIELD_LEAVE")
  Command("CMND_VRFW_MENU_SCENE_PENDING", "chronicle_map")
  local how = VRFW.reset.straight({ menu = "chronicle_mode_top_menu", bgm_stop = true, need_carry = true,
    log = function(text) Log("leave:", text) end })
  Log("leave: reset", tostring(how))
  if how == "refused" then
    VRFW.reset.to_title()
  end
end

local function StartLeaving()
  VRFW.host.command(C.SND, SND_BACK)
  S.mode = "leaving"
  S.leave = coroutine.create(LeaveBody)
end

local function EnterRoom(room, x, y, direction)
  S.room, S.cycles, S.x, S.y, S.direction, S.riding = room, nil, x, y, direction, false
  S.speed, S.hx, S.hy = 0, 0, 0     -- the walk's speed and heading (screen px per frame)
  S.cam_x, S.cam_y = S.x - SCREEN_W / 2, S.y - SCREEN_H / 2   -- the camera starts on the player
  Follow(room)
  Pool.caps[S.L_ROOM] = room.tiles_on_screen
  S.touched = InReach(room)        -- back from a match at the same spot: out of reach first
  S.door_clear = false
  S.mode, S.faded, S.fade_from = "walk", false, S.frame
  Log("room", room.cell, "map", room.id, "spot", x, y, "in reach", tostring(S.touched))
  if room.run_over == true then    -- back from the won final: the level's run is over
    Log("the level's final was won: back to the board")
    StartLeaving()
  end
end

-- the open door the feet stand in (its IE3 warp box)
local function DoorAt(room, x, y)
  for _, door in ipairs(room.door or {}) do
    local r = door.rect
    if door.state == "open" and x >= r[1] and x <= r[3] and y >= r[2] and y <= r[4] then return door end
  end
  return nil
end

local function DoorStep()
  local door = S.door
  if S.door_wait > 0 then
    S.door_wait = S.door_wait - 1
    return
  end
  local room = Command("CMND_VICTORYROADDELUXE_TRAINING_FIELD_ROOM", door.to)
  if type(room) ~= "table" then return end
  local entry = type(room.arrive) == "table" and room.arrive[door.side] or room.player_start
  S.door = nil
  local facing = { N = 0, E = 2, S = 4, W = 6 }
  EnterRoom(room, entry[1], entry[2], facing[door.side] or 4)
end

local function Text(key)
  local s = VRFW.host.command(VRFW.commands.TEXT_GET, Crc(key))
  local ok = s ~= nil
  return ok and type(s) == "string" and s or ""
end

local function AskBody()
  local yes = type(VRFW.question) == "table" and VRFW.question.ask(Text(QUESTION)) == true
  Log("question", yes and "yes" or "no")
  if yes then
    S.mode, S.spot_tries = "touch", 0
  else
    S.mode = "walk"
  end
end

local function InteractPressed()
  local on = VRFW.host.command(VRFW.ids.crc32("CMND_VRFW_INPUT_KEY"), INTERACT_VK)
  local ok = on ~= nil
  local held = ok and on == true
  local edge = held and not S.interact_held
  S.interact_held = held
  return edge or (S.pressed ~= nil and math.floor(S.pressed / INTERACT_PAD) % 2 == 1)
end

local function TalksToGuard(room)
  if room.guard_at == nil or S.frame < (S.talk_from or 0) then return false end
  local dx, dy = S.x - room.guard_at[1], S.y - room.guard_at[2]
  return math.sqrt(dx * dx + dy * dy) <= room.touch_distance and InteractPressed()
end

local function StartRide()
  S.mode, S.moving, S.speed, S.ride = "ride", false, 0, { phase = "walk", wait = RIDE_BOARD_WAIT }
end

-- The character walks to the cart without collision, as IE3's event does, then rides north and the first room fades in.
local function RideStep(room)
  local ride = S.ride
  if ride.phase == "walk" then
    local dx, dy = room.board_at[1] - S.x, room.board_at[2] - S.y
    local left = math.sqrt(dx * dx + dy * dy)
    if left <= room.walk_speed then
      S.x, S.y, S.moving, ride.phase = room.board_at[1], room.board_at[2], false, "board"
    else
      S.x, S.y, S.moving = S.x + dx / left * room.walk_speed, S.y + dy / left * room.walk_speed, true
      S.direction = DirectionOf(dx, dy)
    end
  elseif ride.phase == "board" then
    ride.wait = ride.wait - 1
    if ride.wait <= 0 then
      ride.phase, ride.speed, S.riding, S.direction = "go", room.ride_start, true, 0
      S.x, S.y = room.cart_at[1], room.cart_at[2]
    end
  else
    S.y = S.y - ride.speed
    ride.speed = math.min(ride.speed + room.ride_accel, room.ride_top)
    if S.y <= room.cart_end[2] then
      Log("ride ended, into", tostring(room.ride_to))
      S.door, S.door_wait, S.mode = { to = room.ride_to, side = "N" }, 20, "door"
      VRFW.host.command(VRFW.commands.FADE, 1, 0.3)
    end
  end
  Follow(room)
end

local function GuardBody()
  local room, entry = S.room, S.room.entry
  if room.paid == true then
    StartRide()
    return
  end
  local item = Crc(entry.item)
  local price = VRFW.recruit.price(entry.price)   -- the framework's price: 0 while prices are free
  local currency = Text(GUARD_CURRENCY)
  if VRFW.question.ask(string.format(Text(GUARD_QUESTION), price, currency)) == true then
    if VRFW.recruit.items(item) < price then
      Log("guard: not enough", entry.item)
      VRFW.question.notice(string.format(Text(GUARD_NO_POINTS), price, currency))
    else
      local tries = 0
      while Command("CMND_VICTORYROADDELUXE_TRAINING_FIELD_PAY") ~= true and tries < PAY_TRIES do
        tries = tries + 1
        coroutine.yield()
      end
      if tries < PAY_TRIES and VRFW.recruit.charge(item, price) == true then
        room.paid = true
        Log("guard: paid", price, entry.item)
        StartRide()
        return
      else
        Log("guard: the payment did not go through")
      end
    end
  end
  S.mode, S.talk_from = "walk", S.frame + TALK_PAUSE
end

-- The retail Start menu opens as a child of this root; a graft on it shows the two rows and reports the choice.
local function OpenPause()
  Log("pause menu open")
  VRFW.host.command(CMD.SND_PLAY, SND_OPEN)
  S.mode, S.moving, S.speed, S.leave_asked = "menu", false, 0, false
  VRFW.host.command(CMD.OPEN_MENU, PAUSE_MENU)
end

local function PauseLeaveAsked()
  S.leave_asked = true
end

local function PauseClosed()
  if S.mode ~= "menu" then return end
  Log("pause menu closed", S.leave_asked and "leaving" or "walking on")
  if S.leave_asked then
    StartLeaving()
  else
    S.mode, S.talk_from = "walk", S.frame + TALK_PAUSE
  end
end

function OnInit()
  L_ANCHOR, SND_OPEN = VRFW.ids.crc32("save01_02_list_item"), VRFW.ids.crc32("sy0000")   -- sy0000: the board's Start sound
  S = { frame = 0, mode = "loading", moving = false, faded = false, direction = 4, spot_tries = 0 }
  S.L_ROOM, S.L_GATE, S.L_WALKER = Crc("training_field_room"), Crc("training_field_gate"), Crc("training_field_walker")
  -- the room layer's count comes with the room (tiles_on_screen, EnterRoom)
  Pool = VRFW.screen_kit.new({ log = Log, caps = { [S.L_WALKER] = 5, [S.L_GATE] = 4 } })
  VRFW.menu_event.on(PAUSE_CLOSED, Crc(MENU_NAME), MENU_NAME, PauseClosed)
  VRFW.menu_event.on(PAUSE_LEAVE, Crc(MENU_NAME), MENU_NAME, PauseLeaveAsked)
  local resume = type(VRFW.match_start) == "table" and type(VRFW.match_start.take_resume) == "function" and VRFW.match_start.take_resume() or nil
  local root = VRFW.host.menu_command(2119959601 --[[this menu is the menu scene's root]])
  local okr = root ~= nil
  Log(resume ~= nil and "return from the match" or "enter", okr and root == true and "as its scene's root" or "not its scene's root")
end

function OnSetupLayer(a1, a2)
  if a1 == L_ANCHOR then
    for _, node in ipairs(ANCHOR.TEXTS) do M(C.SET_TEXT, a1, node, "", a2) end
    for _, mesh in ipairs(ANCHOR.MESHES) do M(C.MESH_VISIBLE, a1, mesh, false, a2) end
    M(C.ALPHA, a1, a2, 0, 0)
    M(C.ATTACH_TRACE, a1, a2, ANCHOR.CURSOR, false)
  elseif a1 == S.L_ROOM or a1 == S.L_GATE or a1 == S.L_WALKER then
    M(C.VISIBLE, a1, a2, false)
    if Pool ~= nil then Pool.forget(a1, a2) end
  end
end

function OnOpenLayer(a1, a2)
  if a1 == L_ANCHOR and a2 == 0 then
    M(C.CTRL, L_ANCHOR, true)
    M(C.LIST_NUM, L_ANCHOR, 1)
    M(C.FOCUS_SET, L_ANCHOR, 0)
    M(C.ATTACH_TRACE, L_ANCHOR, 0, ANCHOR.CURSOR, false)
    M(C.POS, L_ANCHOR, -4000, 4000, 0, 0)        -- off screen, still holding the focus
    VRFW.host.menu_command(VRFW.commands.SET_ENABLE_FREE_CURSOR_FOR_VIRTUAL_MOUSE, false)
    S.ready = true
  end
end

function OnBack(a1)
  return 1
end

function OnFunction(a1)
  if a1 == START_MENU and S.mode == "walk" and S.faded then OpenPause() end
  return 1
end

function OnEnter(a1, a2)
  return 1
end

function Step()
  S.frame = S.frame + 1
  if S.mode == "leaving" then
    if S.leave ~= nil and coroutine.status(S.leave) ~= "dead" then
      local ok, err = coroutine.resume(S.leave)
      if not ok then Log("leave error", tostring(err)) end
    end
    return
  end
  if S.room == nil then
    local room = Command("CMND_VICTORYROADDELUXE_TRAINING_FIELD_ROOM", "")
    if type(room) ~= "table" then return end
    local spot = room.spot
    EnterRoom(room, spot and spot.x or room.player_start[1], spot and spot.y or room.player_start[2],
      spot and spot.direction or 4)
    if S.mode == "leaving" then return end
  end
  if Pool.pending() then Pool.settle() end
  if not S.ready then return end
  local room = S.room
  if S.mode == "door" then
    DoorStep()
    return
  elseif S.mode == "ask" then
    if S.ask ~= nil and coroutine.status(S.ask) ~= "dead" then
      local ok, err = coroutine.resume(S.ask)
      if not ok then
        Log("question error", tostring(err))
        S.mode = "walk"
      end
    end
  elseif S.mode == "touch" then
    TouchStep()
  elseif S.mode == "ride" then
    RideStep(room)
  elseif S.mode == "walk" then
    local dx, dy = ReadMove()
    if dx ~= 0 or dy ~= 0 then
      local length = math.sqrt(dx * dx + dy * dy)
      S.hx, S.hy = dx / length, dy / length
      S.speed = math.min(S.speed + room.walk_accel, room.walk_speed)
      S.direction = DirectionOf(dx, dy)
    else
      S.speed = math.max(S.speed - room.walk_decel, 0)
    end
    S.moving = S.speed > 0
    if S.moving then
      local nx, ny = S.x + S.hx * S.speed, S.y + S.hy * S.speed
      if not Blocked(room, nx, S.y) then S.x = nx end
      if not Blocked(room, S.x, ny) then S.y = ny end
    end
    Follow(room)
    local reach = InReach(room)
    if reach and not S.touched then
      S.touched, S.mode, S.moving, S.speed = true, "ask", false, 0
      S.ask = coroutine.create(AskBody)
      Log("touch", tostring(room.rival), "level", room.level, "at", S.x, S.y)
    elseif not reach then
      S.touched = false
    end
    if S.mode == "walk" and TalksToGuard(room) then
      S.mode, S.moving, S.speed = "ask", false, 0
      S.ask = coroutine.create(GuardBody)
    end
    local door = DoorAt(room, S.x, S.y)
    if door == nil then
      S.door_clear = true
    elseif S.mode == "walk" and S.door_clear then
      Log("door", room.cell, door.side, "->", door.to)
      S.moving, S.speed = false, 0
      S.mode, S.door, S.door_wait = "door", door, 20
      VRFW.host.command(VRFW.commands.FADE, 1, 0.3)
      return
    end
  end
  if S.mode == "match" then return end
  -- the field's draw priorities are above the retail menus' own, so its quads stay hidden while the Start menu is up
  if S.mode == "menu" then
    Pool.begin()
    Pool.finish()
    return
  end
  local drawn = Draw()
  -- a scene root fades itself in once its picture covers the 3D pass under it
  if not S.faded and (drawn or S.frame - S.fade_from >= FADE_LIMIT) then
    S.faded = true
    VRFW.host.command(VRFW.commands.FADE, 0, 0.3)
    Log("fade in", drawn and "(room drawn)" or "(the room's picture never loaded)")
  end
end
