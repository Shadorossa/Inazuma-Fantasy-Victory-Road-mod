-- vrfw: order = 900
-- Stat uses: every active mod's VRFW.Character.StatUse declarations (docs/framework/stat-uses.md), the match actions that
-- depend on each stat, answered to the menus that show a stat by CMND_VRFW_STAT_USE.

StatUses = StatUses or {}

local D = VRFW.declarations

local info, warn = VRFW.logger("stat_uses")

local TYPE = "VRFW.Character.StatUse"
local BY_STAT = {}             -- [stat index] = { { key, mod, name_id, rule_id, amount_id, colour, figure, config, param, atlas, icon, option, order }, ... }

-- The figure of one point of use `u`: its per_point, the declaring mod's config value it names, or the game property
-- class member it names (VRFW.game_param); nil and where it was read when unreadable.
local function figure(u)
  if u.figure ~= nil then
    return u.figure
  end
  local v, source
  if u.config ~= nil then
    v, source = VRFW.config(u.config, nil, nil, nil, u.mod), "[config] " .. u.config .. " of " .. u.mod
  else
    local why
    v, why = VRFW.game_param(u.param_class, u.param_member)
    source = "game parameter " .. u.param .. (why and (" (" .. why .. ")") or "")
  end
  if type(v) ~= "number" or v ~= v then
    return nil, source
  end
  return v
end

-- Whether use `u` shows now: no option row, or its row is on.
local function shown(u)
  if u.option == nil then
    return true
  end
  local ok, v = pcall(VRFW.option, u.mod .. "." .. u.option)
  return ok and v ~= nil and v ~= false and v ~= 0
end

-- One use from declaration `d`, or nil and why.
local function use_of(d)
  local v = d.v
  local stat = VRFW.character.stats.INDEX[v.stat]
  if stat == nil then
    return nil, "stat `" .. tostring(v.stat) .. "` is not a stat word"
  end
  local sources = (v.per_point ~= nil and 1 or 0) + (v.per_point_config ~= nil and 1 or 0) + (v.per_point_param ~= nil and 1 or 0)
  if sources ~= 1 then
    return nil, "needs exactly one of per_point, per_point_config and per_point_param"
  end
  local param_class, param_member
  if v.per_point_param ~= nil then
    param_class, param_member = tostring(v.per_point_param):match("^([%a_][%w_]*)%.([%a_][%w_]*)$")   -- C identifiers (calcKP_AGMultiply)
    if param_class == nil then
      return nil, "per_point_param `" .. tostring(v.per_point_param) .. "` is not <class>.<member>"
    end
  end
  local colour = type(v.colour) == "string" and v.colour:match("^#(%x%x%x%x%x%x)$") or nil
  if colour == nil then
    return nil, "colour `" .. tostring(v.colour) .. "` is not #RRGGBB"
  end
  return stat, { key = d.key, mod = d.mod, name_id = VRFW.crc32(v.name), rule_id = VRFW.crc32(v.rule),
    amount_id = VRFW.crc32(v.amount), colour = tonumber(colour, 16), figure = v.per_point, config = v.per_point_config,
    param = v.per_point_param, param_class = param_class, param_member = param_member,
    atlas = VRFW.crc32(v.atlas), icon = VRFW.crc32(v.icon), option = v.option, order = v.order, seen = #(BY_STAT[stat] or {}) }
end

local function load()
  local schema, why = D.schema(TYPE)
  if not schema then
    warn(tostring(why))
    return
  end
  local count = 0
  D.each(D.load(schema, warn), warn, function(d)
    local stat, u = use_of(d)
    if stat == nil then
      warn(d.where .. ": " .. u .. ": left out")
      return
    end
    BY_STAT[stat] = BY_STAT[stat] or {}
    table.insert(BY_STAT[stat], u)
    count = count + 1
  end)
  for _, list in pairs(BY_STAT) do
    table.sort(list, function(a, b)
      if a.order ~= b.order then return a.order < b.order end
      return a.seen < b.seen
    end)
  end
  info(string.format("%d stat use(s) of %s", count, TYPE))
end

--- (stat index, k) -> true, name id, figure of one point, atlas crc, icon crc, rule id, amount id, colour 0xRRGGBB: the
--- k-th use (1-based) of the stat that shows now; false when there is no k-th one. A use whose config or game parameter
--- figure is unreadable is skipped with a warning.
function StatUses.Cmd(stat, k)
  local n = 0
  for _, u in ipairs(BY_STAT[tonumber(stat) or -1] or {}) do
    if shown(u) then
      local value, source = figure(u)
      if value == nil then
        if not u.warned then
          u.warned = true
          warn(string.format("%s: %s is not a number: line left out", u.key, source))
        end
      else
        n = n + 1
        if n == k then
          return true, u.name_id, value, u.atlas, u.icon, u.rule_id, u.amount_id, u.colour
        end
      end
    end
  end
  return false
end

do
  local ok, e = pcall(load)
  if not ok then warn("declarations: " .. tostring(e)) end
end
