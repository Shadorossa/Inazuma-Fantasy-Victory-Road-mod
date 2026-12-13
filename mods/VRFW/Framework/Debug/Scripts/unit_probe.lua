-- vrfw: order = 1040
-- Match unit probe (log only, docs/framework/match-unit-probe.md; only with [config.debug] unit_probe on): at the start of a match and at its first ball
-- possession, every live match unit with its pool index, handle and character, the actor that plays it and that
-- actor's team, the user's team, and the characters two units play. With the install lines of the plugin
-- (`unit probe: install`) it tells whether a unit's side is known where its moves are installed (card builds wave 6b).

local Memory = VRFW.memory
local u32, hex = VRFW.ids.unsigned, VRFW.ids.hex_text
local info, warn = VRFW.logger("unit_probe")

local UNITS = "Match.SoccerUnits"
local MATCH_INFO = "unit_probe_match_info"
-- the matches of a session the probe logs ([config.unit_probe] matches; 0 = none)
local MATCHES_KEY = "unit_probe.matches"
-- the debug switch that turns the probe on ([config.debug] unit_probe; the plugin reads the same switch)
local SWITCH_KEY = "debug.unit_probe"

local matches_logged, dumped = 0, {}

local function fields()
  return VRFW.game.fields({
    stride = "Match.UnitStride", handle = "Match.UnitHandle", pool = "Match.UnitPoolSize", chara = "MatchUnit.Chara",
    side = "MatchInfo.UserTeam",
  })
end

-- One dump of the live units, named by `moment`.
local function dump(moment)
  local F, missing = fields()
  local units = VRFW.game.global(UNITS)
  if F == nil or units == nil then
    warn(string.format("%s: no dump (%s)", moment, F == nil and ("no profile field " .. tostring(missing)) or "no unit pool"))
    return
  end
  local by_unit = {}
  for _, a in ipairs(VRFW.players.list()) do
    local unit = VRFW.players.unit_of(a.address)
    if unit ~= nil then by_unit[unit] = a end
  end
  local m = VRFW.game.global(MATCH_INFO)
  local user = m and Memory.read("u8", m + F.side)
  info(string.format("%s: user team %s", moment, tostring(user)))
  local charas, live = {}, 0
  for k = 0, F.pool - 1 do
    local unit = units + k * F.stride
    local handle = u32(Memory.read("u32", unit + F.handle))
    if handle ~= 0 then
      live = live + 1
      local chara = u32(Memory.read("u32", unit + F.chara))
      local a = by_unit[unit]
      info(string.format("%s: unit index %d handle %s chara %s actor %s team %s", moment, k, hex(handle), hex(chara),
        a and tostring(a.index) or "none", a and tostring(a.team) or "-"))
      if chara ~= 0 then
        charas[chara] = charas[chara] or {}
        table.insert(charas[chara], k)
      end
    end
  end
  for chara, list in pairs(charas) do
    if #list > 1 then
      local shown = {}
      for i, k in ipairs(list) do shown[i] = tostring(k) end
      info(string.format("%s: chara %s SHARED by units %s", moment, hex(chara), table.concat(shown, ",")))
    end
  end
  info(string.format("%s: %d live unit(s)", moment, live))
end

local function wanted()
  local n = tonumber(VRFW.config(MATCHES_KEY)) or 0
  return matches_logged < n
end

-- only with the debug switch on: no handler at all otherwise (owner 2026-11-26: a log-only probe costs no match start)
if VRFW.config(SWITCH_KEY, false) == true then
  VRFW.on("match:start", function()
    dumped = {}
    if not wanted() then return end
    matches_logged = matches_logged + 1
    dumped.on = true
    dump("match start")
  end)

  VRFW.on("match:possession", function()
    if not dumped.on or dumped.possession then return end
    dumped.possession = true
    dump("first possession")
  end)
end
