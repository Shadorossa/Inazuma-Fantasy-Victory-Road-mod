-- vrfw: switch = "pressing"
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.Pressing = VictoryRoadDeluxe.Pressing or {}
local P = VictoryRoadDeluxe.Pressing
local info = VRFW.logger("pressing")
local clamp = VRFW.value.clamp
local hex = VRFW.ids.hex_text

-- Cover: while a player presses, the nearest free teammate goal side of the ball runs into the spot he left.
local RAW = VRFW.config("pressing", {})
local RAW_COVER = type(RAW.cover) == "table" and RAW.cover or {}
local SETTINGS = {
  max_coverers = math.floor(clamp(RAW_COVER.max_coverers, 4, 0, 10)),
  radius_m = clamp(RAW_COVER.radius_m, 25, 0, 200),
  behind_ball_m = clamp(RAW_COVER.behind_ball_m, 2, 0, 100),
  goal_side_m = clamp(RAW_COVER.goal_side_m, 4, 0, 100),
  carrier_clear_m = clamp(RAW_COVER.carrier_clear_m, 5, 0, 100),
  release_ms = math.floor(clamp(RAW_COVER.release_ms, 800, 0, 10000)),
}

-- Per team: presser handle -> { spot_x, spot_z (where he stood when the press took him), coverer, release_at, missing }.
local covers = { [0] = {}, [1] = {} }

local function dist(ax, az, bx, bz)
  local dx, dz = ax - bx, az - bz
  return math.sqrt(dx * dx + dz * dz)
end

-- The direction of the team's own goal along z from the ball (+1 or -1) and the goal line z; nil = no pitch data.
local function goal_direction(team, bz)
  local ok, _, gz = pcall(VRFW.ai.own_goal, team)
  if not ok or not gz then return nil end
  return gz >= bz and 1 or -1, gz
end

-- The cover spot: the presser's spot, kept at least goal_side_m goal side of the ball and never past the goal line.
local function cover_spot(entry, bz, direction, goal_z)
  local spot_z = entry.spot_z
  if (spot_z - bz) * direction < SETTINGS.goal_side_m then spot_z = bz + direction * SETTINGS.goal_side_m end
  if (goal_z - spot_z) * direction < 0 then spot_z = goal_z end
  return entry.spot_x, spot_z
end

-- True when the player may cover: an outfield player of the game's AI, free, goal side of the ball, not at the carrier.
local function can_cover(p, bx, bz, direction, pressing, taken)
  if p.keeper or p.controlled or p.ball or p.moving or pressing[p.handle] or taken[p.handle] then return false end
  if (p.z - bz) * direction < SETTINGS.behind_ball_m then return false end
  return dist(p.x, p.z, bx, bz) > SETTINGS.carrier_clear_m
end

-- The free teammate nearest to the spot within radius_m, and his distance; nil = nobody.
local function nearest_coverer(players, spot_x, spot_z, bx, bz, direction, pressing, taken)
  local best, best_d = nil, nil
  for _, p in ipairs(players) do
    if can_cover(p, bx, bz, direction, pressing, taken) then
      local d = dist(p.x, p.z, spot_x, spot_z)
      if d <= SETTINGS.radius_m and (best_d == nil or d < best_d) then best, best_d = p, d end
    end
  end
  return best, best_d
end

local function release_coverer(team, presser, entry, why)
  if not entry.coverer then return end
  pcall(VRFW.ai.release, entry.coverer)
  info(string.format("T%d: cover of %s by %s ends (%s)", team, hex(presser), hex(entry.coverer), why))
  entry.coverer = nil
end

-- A run (no sprint) as long as one press order; refreshed at each press step (every order_ms / 2) like the press.
local function run_order()
  return { sprint = false, ms = P.settings and P.settings.order_ms }
end

local function sorted_handles(set)
  local list = {}
  for hdl in pairs(set) do list[#list + 1] = hdl end
  table.sort(list)
  return list
end

-- Starts the press clock of each new presser (his spot now) and the release clock of each presser who stopped.
local function update_entries(team, by_handle, pressing, now)
  local team_covers = covers[team]
  for _, presser in ipairs(sorted_handles(team_covers)) do
    local entry = team_covers[presser]
    if entry.coverer and pressing[entry.coverer] then
      info(string.format("T%d: cover of %s by %s ends (he presses now)", team, hex(presser), hex(entry.coverer)))
      entry.coverer = nil
    end
    if pressing[presser] then
      entry.release_at = nil
    elseif not entry.release_at then
      entry.release_at = now + SETTINGS.release_ms
    elseif now >= entry.release_at then
      release_coverer(team, presser, entry, "the press ended")
      team_covers[presser] = nil
    end
  end
  for _, presser in ipairs(sorted_handles(pressing)) do
    local p = by_handle[presser]
    if not team_covers[presser] and p then team_covers[presser] = { spot_x = p.x, spot_z = p.z } end
  end
end

-- Gives each uncovered presser the nearest free teammate while fewer than max_coverers cover.
local function choose_coverers(team, players, bx, bz, direction, goal_z, pressing)
  local team_covers = covers[team]
  local taken, active = {}, 0
  for _, entry in pairs(team_covers) do
    if entry.coverer then taken[entry.coverer], active = true, active + 1 end
  end
  for _, presser in ipairs(sorted_handles(team_covers)) do
    local entry = team_covers[presser]
    if active >= SETTINGS.max_coverers then return end
    if pressing[presser] and not entry.coverer then
      local spot_x, spot_z = cover_spot(entry, bz, direction, goal_z)
      local p, d = nearest_coverer(players, spot_x, spot_z, bx, bz, direction, pressing, taken)
      if p then
        entry.coverer, entry.missing = p.handle, nil
        taken[p.handle], active = true, active + 1
        info(string.format("T%d: %s covers the spot of the presser %s (%.1f m away, spot %.1f, %.1f)", team, hex(p.handle),
          hex(presser), d, spot_x, spot_z))
      elseif not entry.missing then
        entry.missing = true
        info(string.format("T%d: nobody covers the spot of the presser %s (none free goal side within %.0f m)", team,
          hex(presser), SETTINGS.radius_m))
      end
    end
  end
end

-- Refreshes every coverer's run to his spot; a refused order frees the spot for another teammate.
local function refresh_orders(team, bz, direction, goal_z)
  local team_covers = covers[team]
  for _, presser in ipairs(sorted_handles(team_covers)) do
    local entry = team_covers[presser]
    if entry.coverer then
      local spot_x, spot_z = cover_spot(entry, bz, direction, goal_z)
      local ok, done, why = pcall(VRFW.ai.move, entry.coverer, { x = spot_x, z = spot_z }, run_order())
      if not (ok and done) then
        info(string.format("T%d: cover of %s by %s ends (order refused: %s)", team, hex(presser), hex(entry.coverer),
          tostring(ok and why or done)))
        entry.coverer = nil
      end
    end
  end
end

local Cover = {}

-- Releases every coverer of a team at once (possession changed, play stopped).
function Cover.stop(team, why)
  local team_covers = covers[team]
  if next(team_covers) == nil then return end
  for _, presser in ipairs(sorted_handles(team_covers)) do release_coverer(team, presser, team_covers[presser], why) end
  covers[team] = {}
end

-- One frame of a defending team: `pressing` is the set of its pressers, (bx, bz) the ball's press point.
function Cover.frame(team, bx, bz, pressing, now)
  -- nobody presses and no cover runs: nothing to start, follow or release (no pitch or player read)
  if next(pressing) == nil and next(covers[team]) == nil then return end
  local direction, goal_z = goal_direction(team, bz)
  if not direction then
    Cover.stop(team, "no pitch data")
    return
  end
  local ok, players = pcall(VRFW.ai.players, team)
  if not ok or type(players) ~= "table" then return end
  local by_handle = {}
  for _, p in ipairs(players) do by_handle[p.handle] = p end
  update_entries(team, by_handle, pressing, now)
  choose_coverers(team, players, bx, bz, direction, goal_z, pressing)
  refresh_orders(team, bz, direction, goal_z)
end

function Cover.reset()
  Cover.stop(0, "match reset")
  Cover.stop(1, "match reset")
end

P.Cover = Cover

info(string.format("cover: up to %d coverers within %.0f m of the spot, at least %.1f m goal side of the ball (spot %.1f m), "
  .. "never within %.1f m of the carrier, released %d ms after the press", SETTINGS.max_coverers, SETTINGS.radius_m,
  SETTINGS.behind_ball_m, SETTINGS.goal_side_m, SETTINGS.carrier_clear_m, SETTINGS.release_ms))
