-- The archetypes of the player's team on the controlled player's circle of a match (docs/framework/archetype.md §6):
-- the main one where the game draws its own, a second one on its right and a third one on its left, smaller, each with
-- its icon and its level (Menus/match_circle.toml). Drawn when a circle is set up and when the feed VRFW.archetypes
-- (Scripts/archetype_feed.lua) says that a side's archetypes or ranks changed: never every frame. VRFW.archetype is a
-- lazy library: read only in callbacks.
VRFW.archetype_wraps = VRFW.archetype_wraps or {}
local W = VRFW.archetype_wraps

local CIRCLE = 2516761505        -- soccer02_20_ctrl_chara_circle_player
local CIRCLE_ENEMY = 1003924641  -- soccer02_20_ctrl_chara_circle_enemy
local ATLAS = 529055163          -- the circle's atlas (soccer02_20)
local FEED, TAG = "VRFW.archetypes", "VRFW.archetype_circle"
local MARKS = 5
-- the icon of each of the game's six archetypes on the circle: icon_build_gauge01 .. 06
local GAME_ICONS = { [0] = 1420168921, 3450822499, 3131600885, 617413206, 1405864640, 3401751418 }
local MAIN_SLOT = GAME_ICONS[0]
-- the size of the unlit mark of each shape (the layout's _build_off01 .. 05)
local MARK_SIZE = { { 32, 32 }, { 32, 32 }, { 32, 28 }, { 36, 32 }, { 36, 36 } }

-- one side gauge: its nodes; `shape(level)` = which of the arc's five mark shapes stands for that level
local function arm(ending, shape)
  local a = { pivot = VRFW.crc32("_pos_build" .. ending), slot = VRFW.crc32("icon_build_gauge01" .. ending), marks = {} }
  for level = 1, MARKS do
    local n = shape(level)
    a.marks[level] = { on = VRFW.crc32("_pos_build_on0" .. n .. ending), off = VRFW.crc32("_build_off0" .. n .. ending),
      size = MARK_SIZE[n] }
  end
  return a
end
local ARMS = { [2] = arm("_b", function(level) return level end), [3] = arm("_c", function(level) return MARKS + 1 - level end) }

-- circles: the circle instances set up now; extra: a side gauge shows; main, rank: the mod's main archetype and its
-- rank last drawn; circle_owed: the arguments of the one UpdateCharaCircle this frame's setups left for the next step
local st = { circles = {}, extra = false, main = nil, rank = 0, circle_owed = nil }

local function size(instance, node, w, h)
  VRFW.host.menu_command(VRFW.commands.NODE_SIZE, CIRCLE, instance, node, w, h)
end

local function draw_arm(instance, a, x)
  size(instance, a.pivot, x and 1 or 0, x and 1 or 0)
  if x == nil then return end
  local declared = VRFW.archetype.info(x.number)
  VRFW.archetype.sprite(CIRCLE, instance, ATLAS, declared and declared.gauge or GAME_ICONS[x.number], a.slot)
  for level, mark in ipairs(a.marks) do
    local lit = level <= x.rank
    size(instance, mark.on, lit and 1 or 0, lit and 1 or 0)
    size(instance, mark.off, lit and 0 or mark.size[1], lit and 0 or mark.size[2])
  end
end

local function draw_circle(instance, list)
  local main = list[1] and VRFW.archetype.info(list[1].number)
  if main ~= nil and (main.gauge or 0) ~= 0 then
    VRFW.archetype.sprite(CIRCLE, instance, ATLAS, main.gauge, MAIN_SLOT)
  end
  if #list > 1 or st.extra then
    for place, a in pairs(ARMS) do draw_arm(instance, a, list[place]) end
  end
end

local function own_list()
  local ok, side = pcall(GetTeamNoSelf)
  return VRFW.archetype.match_list(ok and side or nil)
end

-- the archetypes or the ranks changed: every circle again, and the game's rank-up effect for a mod's main archetype
local function on_feed()
  local list = own_list()
  for instance in pairs(st.circles) do draw_circle(instance, list) end
  st.extra = #list > 1
  local main, rank = VRFW.archetype.declared(list)
  if main ~= nil and main == st.main and rank > st.rank and next(st.circles) ~= nil
      and type(PlayBuildChargeUpEffectAnime) == "function" then
    pcall(PlayBuildChargeUpEffectAnime, st.rank, math.min(rank, MARKS))
  end
  st.main, st.rank = main, rank or 0
end

-- Retail OnSetupSoccerMenuLayer runs UpdateCharaCircle (every circle instance of both teams) at the setup of EACH
-- circle instance: when the match HUD opens again that is instances x instances updates in one frame (owner log
-- 2026-12-11: ~12,800 commands, a 100-127 ms frame). The update is held during the setup and run once at the next
-- step, which leaves the circles as the last of those updates did.
local function setup_holding_circle_update(orig, a1, a2, ...)
  local update = _G.UpdateCharaCircle
  if type(update) ~= "function" then return orig(a1, a2, ...) end
  _G.UpdateCharaCircle = function(...) st.circle_owed = table.pack(...) end
  local r = table.pack(pcall(orig, a1, a2, ...))
  _G.UpdateCharaCircle = update
  if not r[1] then error(r[2], 0) end
  return table.unpack(r, 2, r.n)
end

local function wrap(name, make)
  local orig = _G[name]
  if type(orig) ~= "function" or orig == W[name] then return end
  W[name] = make(orig)
  _G[name] = W[name]
end

wrap("OnInitSoccerMenu", function(orig)
  return function(...)
    local r = orig(...)
    st.circles, st.extra, st.main, st.rank, st.circle_owed = {}, false, nil, 0, nil
    return r
  end
end)

wrap("OnSetupSoccerMenuLayer", function(orig)
  return function(a1, a2, ...)
    if a1 ~= CIRCLE and a1 ~= CIRCLE_ENEMY then return orig(a1, a2, ...) end
    local r = setup_holding_circle_update(orig, a1, a2, ...)
    -- the side gauges' icons have a picture also while they are put away: the game draws a quad of size 0 too
    for _, a in pairs(ARMS) do VRFW.archetype.sprite(a1, a2, ATLAS, GAME_ICONS[0], a.slot) end
    if a1 == CIRCLE then
      VRFW.menu_event.listen(FEED, TAG, on_feed)
      st.circles[a2] = true
      local list = own_list()
      draw_circle(a2, list)
      st.extra = st.extra or #list > 1
    end
    return r
  end
end)

wrap("OnCloseSoccerMenuLayer", function(orig)
  return function(a1, a2, ...)
    if a1 == CIRCLE then st.circles[a2] = nil end
    return orig(a1, a2, ...)
  end
end)

wrap("StepSoccerMenu", function(orig)
  return function(...)
    local r = orig(...)
    local owed = st.circle_owed
    if owed ~= nil and type(_G.UpdateCharaCircle) == "function" then
      st.circle_owed = nil
      _G.UpdateCharaCircle(table.unpack(owed, 1, owed.n))
    end
    return r
  end
end)
