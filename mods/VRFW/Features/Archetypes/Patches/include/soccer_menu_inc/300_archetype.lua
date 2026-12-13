
VRFW.archetype = VRFW.archetype or {}
local A = VRFW.archetype
A.CMD_MATCH = A.CMD_MATCH or 2854479468  -- CMND_VRFW_ARCHETYPE_MATCH
A.CMD_INFO = A.CMD_INFO or 3552358290    -- CMND_VRFW_ARCHETYPE_INFO

local CIRCLE = 2516761505      -- soccer02_20_ctrl_chara_circle_player
local CIRCLE_ENEMY = 1003924641  -- soccer02_20_ctrl_chara_circle_enemy
local GAUGE_TEX = 529055163
local GAUGE_DMY = 1420168921   -- icon_build_gauge01: the retail slot the icon goes on.
local POLL = 15                -- frames between two polls of the rank

local function self_side()
  if type(GetTeamNoSelf) ~= "function" then return nil end
  local ok, t = pcall(GetTeamNoSelf)
  if ok and (t == 0 or t == 1) then return t end
  return nil
end

local function side_archetype(side)
  if side == nil then return nil end
  local b, rank = VRFW.host.command(A.CMD_MATCH, side)
  if type(b) == "number" and b >= 7 then return b, rank or 0 end
  return nil
end

local function gauge_icon(b)
  local has, _, _, _, _, gauge = VRFW.host.command(A.CMD_INFO, b)
  if has == true and type(gauge) == "number" and gauge ~= 0 then return gauge end
  return nil
end

--- Internal: table holding the wrappers installed on the soccer_menu VM for archetype display.
A.soccer_menu = A.soccer_menu or {}
local W = A.soccer_menu
-- circle_owed: the arguments of the one UpdateCharaCircle the circle setups of this frame left for the next step
local st = { frames = 0, rank = nil, circle_owed = nil }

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
  local cur = _G[name]
  if type(cur) ~= "function" or cur == W[name] then return end
  W[name] = make(cur)
  _G[name] = W[name]
end

wrap("OnInitSoccerMenu", function(orig)
  return function(...)
    local r = orig(...)
    st.frames, st.rank, st.circle_owed = 0, nil, nil
    return r
  end
end)

wrap("OnSetupSoccerMenuLayer", function(orig)
  return function(a1, a2, ...)
    local r
    if a1 == CIRCLE or a1 == CIRCLE_ENEMY then
      r = setup_holding_circle_update(orig, a1, a2, ...)
    else
      r = orig(a1, a2, ...)
    end
    if a1 == CIRCLE then
      local b = side_archetype(self_side())
      local icon = b and gauge_icon(b)
      if icon then VRFW.host.menu_command(558735651, a1, GAUGE_TEX, icon, GAUGE_DMY, 0, a2) end
    end
    return r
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
    st.frames = st.frames + 1
    if st.frames >= POLL then
      st.frames = 0
      local b, rank = side_archetype(self_side())
      if b then
        if st.rank ~= nil and rank > st.rank and type(PlayBuildChargeUpEffectAnime) == "function" then
          pcall(PlayBuildChargeUpEffectAnime, st.rank, math.min(rank, 5))
        end
        st.rank = rank
      else
        st.rank = nil
      end
    end
    return r
  end
end)
