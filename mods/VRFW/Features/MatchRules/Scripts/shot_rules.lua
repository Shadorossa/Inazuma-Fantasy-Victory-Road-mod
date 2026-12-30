-- vrfw: order = 840
-- Shot / zone rules (Match/ShotRules/*.toml, type VRFW.Match.ShotRule, schema 1); native side: Features/MatchRules/Code/shot_rules.toml.

local D = VRFW.declarations

local info, warn = VRFW.logger("shot_rules")

local BOX = "ShotZone.Box"
local KEY_BALL, KEY_SETPIECE = "VRFW.shot_zone.ball", "VRFW.shot_zone.setpiece"
local KEY_PLAY_FLAGS, KEY_LINE, KEY_CHAIN = "VRFW.shot_zone.play_flags", "VRFW.shot_zone.line", "VRFW.shot_zone.chain_retail"
-- the play controller's flags offset (game profile; it moves between builds)
local PLAY_FLAGS_FIELD = "Match.PlayControlFlags"
local ZONE_HOOKS = { "ShotZone.Area", "ShotZone.AreaAny" }
local ANY_FIRST = 10

local AREAS = { retail = true, penalty_box = true, goal_area = true }
local BAND = 1e9
local MAX_FIELD_LOGS = 20

-- long-shot sites: bytes that pass the check (`on`) and the game's (`off`), as in Features/MatchRules/Code/shot_rules.toml
local LONG_PATCHES = {
  { name = "ShotRules.LongShotZone", on = "0C 01 90 90", off = "F6 46 08 04" },
  { name = "ShotRules.LongShotKeep", on = "B0 01 90 90 90 90 90 90", off = "8B 46 08 C1 E8 02 24 01" },
}

local rd = VRFW.memory.read

local global = VRFW.game.global
local Pitch = VRFW.match.pitch

local ZONE = nil
local LONG_FLAGS = {}   -- { flag, mod } of every [[VRFW.LongShot]]

local function config_value(mod, path)
  if type(path) ~= "string" or path == "" then return nil end
  local ok, v = pcall(VRFW.files.config, path, mod)
  if ok then return v end
  return nil
end

-- the valid [[VRFW.ZoneArea]] declarations, load order
local ZONE_DECLS = {}
-- the detours are in: they stay until the game closes (VRFW.hook.apply is once per session)
local zone_hooks_in = false
-- with the detours in and no zone declared by a mod that is on: every side answers with the game's band
local RETAIL_ZONE = { margin = 0, scale = 1, area = "retail", user_area = "retail", rival_area = "retail", chain_retail = true }

-- the value of a declaration's `when_option` row (the declaring mod's, or a full <prefix>.<id> key); nil = no such row set
local function option_value(d)
  local id = d.v.when_option
  if type(id) ~= "string" or id == "" then return nil end
  local ok, v = pcall(VRFW.option, id:find(".", 1, true) and id or (d.mod .. "." .. id))
  if ok then return v end
  return nil
end

-- a declaration counts while its live switch acts (its file's `switch` row, else its mod) and its `when_option` row (if
-- any) is not 0
local function decl_applies(d)
  if not VRFW.mod_is_on_now(d.live or d.mod) then return false end
  local v = option_value(d)
  return v == nil or (v ~= 0 and v ~= false)
end

local function pick_zone()
  local z = {}
  for _, d in ipairs(ZONE_DECLS) do
    if decl_applies(d) then
      local v = d.v
      for _, k in ipairs({ "area", "user_area", "rival_area", "scale", "scale_config", "margin_m", "margin_config", "chain_area", "chain_area_config", "extra_state" }) do
        if d.given[k] or z[k] == nil then z[k] = { value = v[k], mod = d.mod, given = d.given[k] } end
      end
    end
  end
  local function side_area(k)
    local v = z[k] and z[k].value
    if type(v) == "string" and v ~= "" then return v end
    return z.area and z.area.value or "retail"
  end
  local user_area, rival_area = side_area("user_area"), side_area("rival_area")
  if z.area and (z.area.value ~= "retail" or user_area ~= "retail" or rival_area ~= "retail") then
    local m = tonumber(z.margin_m.value) or 0
    local cm = config_value(z.margin_config.mod, z.margin_config.value)
    if cm ~= nil then m = tonumber(cm) or 0 end
    if m ~= m or m < 0 then m = 0 end
    if m > 20 then m = 20 end
    local chain = z.chain_area.value
    local cc = config_value(z.chain_area_config.mod, z.chain_area_config.value)
    if cc ~= nil then chain = tostring(cc) end
    local extra = z.extra_state.value
    local scale = tonumber(z.scale and z.scale.value) or 1
    local cs = z.scale_config and config_value(z.scale_config.mod, z.scale_config.value)
    if cs ~= nil then scale = tonumber(cs) or scale end
    if scale ~= scale or scale < 0.5 then scale = 0.5 end
    if scale > 3 then scale = 3 end
    ZONE = { margin = m, scale = scale, area = z.area.value, user_area = user_area, rival_area = rival_area,
      chain_retail = chain ~= "box", extra = (type(extra) == "string" and extra ~= "") and extra or nil }
    local parts, all = {}, true
    for _, h in ipairs(ZONE_HOOKS) do
      local ok, done, e = pcall(VRFW.hook.apply, h)
      local live = ok and done == true
      all = all and live
      parts[#parts + 1] = h .. (live and " installed" or (" NOT installed (" .. tostring(ok and e or done) .. ")"))
    end
    info(string.format("zone area: %s (%s; with a user side: yours %s, the rival's %s), scale %.2f, margin %.1f m, chains on %s%s; %s",
      z.area.value, z.area.mod, user_area, rival_area, scale, m,
      ZONE.chain_retail and "the game's own area" or "the box", ZONE.extra and (", extra metres from " .. ZONE.extra .. ".0 / .1") or "",
      table.concat(parts, ", ")))
    zone_hooks_in = all
    if not all then
      warn("zone area: a detour is missing: the game's band stays for its callers")
      if not select(2, pcall(VRFW.is_on, "ShotZone.Area")) then ZONE = nil end
    end
  else
    ZONE = zone_hooks_in and RETAIL_ZONE or nil
    info("zone area: " .. (z.area and ("retail (" .. z.area.mod .. ")") or "no mod declares it") .. ": the game's band")
  end
end

local function start()
  local schema, why = D.schema("VRFW.Match.ShotRule")
  if not schema then
    warn(why .. ": the shot / zone rules stay the game's")
    return
  end
  local decls, skipped = D.load(schema, warn)
  for _, d in ipairs(decls) do
    if d.entry == "ZoneArea" then
      local v = d.v
      local bad = nil
      for _, k in ipairs({ "area", "user_area", "rival_area" }) do
        if (k == "area" or (v[k] or "") ~= "") and not AREAS[v[k]] then bad = k end
      end
      if bad then
        warn(string.format("%s: %s = %q: \"retail\", \"penalty_box\" or \"goal_area\": left out", d.where, bad, tostring(v[bad])))
      elseif v.chain_area ~= "retail" and v.chain_area ~= "box" then
        warn(string.format("%s: chain_area = %q: \"retail\" or \"box\": left out", d.where, v.chain_area))
      else
        ZONE_DECLS[#ZONE_DECLS + 1] = d
      end
    elseif d.entry == "LongShot" then
      LONG_FLAGS[#LONG_FLAGS + 1] = { flag = d.v.all_moves_flag, mod = d.mod }
    end
  end
  pick_zone()
  if #LONG_FLAGS > 0 then
    local parts = {}
    for _, f in ipairs(LONG_FLAGS) do parts[#parts + 1] = f.flag .. " (" .. f.mod .. ")" end
    info("long shots: every shot move while a flag is on during a match: " .. table.concat(parts, ", "))
  end
  if (skipped or 0) > 0 then info(string.format("%d declaration(s) left out by `when`", skipped)) end
end

start()

local chain_published, play_flags_off = false, nil

local EXTRA = { [0] = 0, [1] = 0 }   -- the extras of the last read (one table, filled again)
local EXTRA_KEYS = nil               -- the state keys <extra>.0 / <extra>.1

local function extras()
  local out = EXTRA
  out[0], out[1] = 0, 0
  if not ZONE or not ZONE.extra then return out end
  if not EXTRA_KEYS then EXTRA_KEYS = { [0] = ZONE.extra .. ".0", [1] = ZONE.extra .. ".1" } end
  for t = 0, 1 do
    local ok, v = pcall(VRFW.state, EXTRA_KEYS[t])
    v = ok and tonumber(v) or 0
    if v ~= v or v < 0 then v = 0 end
    out[t] = v
  end
  return out
end

-- the game's zone line (zoneLineFieldRateZ, f32)
local LINE_ADDR = nil
local function zone_line()
  if not LINE_ADDR then
    local a = VRFW.memory.global_addr("shot_zone_line")
    local ok = a ~= nil
    if ok and type(a) == "number" and a >= 0x10000 then LINE_ADDR = a end
  end
  return rd("f32", LINE_ADDR)
end

-- a box x the scale (width about its centre, depth from the goal line toward the centre), widened by the margin + extra
local function rect(b, extra, field)
  local m = math.min(ZONE.margin + (extra or 0), 20)
  local s = ZONE.scale or 1
  local xl, xh = math.min(b.x0, b.x1), math.max(b.x0, b.x1)
  local zl, zh = math.min(b.z0, b.z1), math.max(b.z0, b.z1)
  if s ~= 1 then
    local cx, hw = (xl + xh) / 2, (xh - xl) / 2 * s
    xl, xh = cx - hw, cx + hw
    local grow = (zh - zl) * (s - 1)
    -- the goal line is the edge farther from the pitch's centre
    if math.abs(zh - field.centre_z) >= math.abs(zl - field.centre_z) then zl = zl - grow else zh = zh + grow end
  end
  return { x0 = xl - m, x1 = xh + m, z0 = zl - m, z1 = zh + m }
end

-- the game's own band for attack sign `sign`: every x, the depth past the zone line (nil: line unknown)
local function band(field, sign)
  local line = zone_line()
  if not line or sign == 0 then return nil end
  local edge = field.centre_z + sign * line * field.half_z
  if sign > 0 then return { x0 = -BAND, x1 = BAND, z0 = edge, z1 = BAND } end
  return { x0 = -BAND, x1 = BAND, z0 = -BAND, z1 = edge }
end

-- the rectangle of an area kind for a team with attack sign `sign`
local function area_rect(kind, field, sign, extra)
  if kind == "retail" then return band(field, sign) end
  local b = Pitch.box(field, sign, kind)
  return b and rect(b, extra, field) or nil
end

-- whether both sides are played by users: a match of the game's own online, where each PC's user side is another one
local function two_users()
  local state = VRFW.native_online.state()
  return state == "host" or state == "guest"
end

-- the area kind of a team: a user's side / the CPU's when the match has a user side, else `area`
local function kind_of(team, user)
  if user == 0 or user == 1 then return (team == user or two_users()) and ZONE.user_area or ZONE.rival_area end
  return ZONE.area
end

-- the last value written to each per-match state key (written again only when it changes)
local PUBLISHED = {}
local function publish(key, value)
  if PUBLISHED[key] == value and value ~= nil then return end
  PUBLISHED[key] = value
  pcall(VRFW.state.set, key, value)
end

-- keys read by the retail answers: the play controller flags address (every refresh), line address and switch (once)
local function publish_chain()
  if not chain_published then
    chain_published = true
    local retail = ZONE.chain_retail
    local line = VRFW.memory.global_addr("shot_zone_line")
    local ok = line ~= nil
    if ok and type(line) == "number" and line >= 0x10000 then
      pcall(VRFW.state.set, KEY_LINE, line)
    else
      warn("zone area: no zone line address: a running zone and shot chains use the box")
      retail = false
    end
    local okf, off = pcall(VRFW.game.field, PLAY_FLAGS_FIELD)
    if okf and type(off) == "number" and off > 0 then
      play_flags_off = off
    else
      warn(string.format("zone area: game profile field %s does not resolve (%s): a running zone and shot chains use the box",
        PLAY_FLAGS_FIELD, tostring(okf and VRFW.game.status(PLAY_FLAGS_FIELD) or off)))
      retail = false
    end
    pcall(VRFW.state.set, KEY_CHAIN, retail and 1 or 0)
    info(string.format("zone area: a running zone and shot chains: %s; play control flags at +0x%X",
      retail and "the game's own area (chain_area = \"retail\")" or "the box", play_flags_off or 0))
  end
  local ctrl = global("shot_zone_play_ctrl")
  publish(KEY_PLAY_FLAGS, (ctrl and play_flags_off) and (ctrl + play_flags_off) or 0)
end

local last_sig, field_logs, filled = nil, 0, false
local SIG_NOW = {}

local function sig_changed(now, n)
  if last_sig == nil then return true end
  for i = 1, n do
    local a, b = now[i], last_sig[i]
    if a ~= b and not (a ~= a and b ~= b) then return true end
  end
  return false
end

local function clear()
  if filled then
    pcall(VRFW.native.table_clear, BOX)
    filled = false
  end
  last_sig = nil
end

local function fmt_box(b)
  return string.format("x %.2f..%.2f z %.2f..%.2f", math.min(b.x0, b.x1), math.max(b.x0, b.x1), math.min(b.z0, b.z1), math.max(b.z0, b.z1))
end

local function refresh(ev)
  publish(KEY_BALL, global("shot_zone_ball"))
  publish(KEY_SETPIECE, global("shot_zone_setpiece"))
  publish_chain()
  local field = Pitch.field()
  if not field or not (field.half_z > 0) then
    clear()
    return
  end
  local s0, s1 = Pitch.attack_sign(0), Pitch.attack_sign(1)
  local b1, b2 = field.boxes[1], field.boxes[2]
  local ex = extras()
  local user = ev and ev.match and ev.match.user_team
  local k0, k1 = kind_of(0, user), kind_of(1, user)
  local line = zone_line() or 0
  local sig = SIG_NOW
  sig[1], sig[2], sig[3], sig[4], sig[5], sig[6], sig[7], sig[8] = s0, s1, field.centre_z, field.half_z, b1.x0, b1.z0, b1.x1, b1.z1
  sig[9], sig[10], sig[11], sig[12], sig[13], sig[14], sig[15], sig[16], sig[17] = b2.x0, b2.z0, b2.x1, b2.z1, ex[0], ex[1], k0, k1, line
  if not sig_changed(sig, 17) then return end
  last_sig = { table.unpack(sig, 1, 17) }
  -- the field half a team attacks gets that team's rectangle (IsInAnyZoneArea); a half nobody attacks: `area`
  local entries, halves, parts = {}, {}, {}
  for team, s in pairs({ [0] = s0, [1] = s1 }) do
    local kind = team == 0 and k0 or k1
    local r = area_rect(kind, field, s, ex[team])
    local b = Pitch.box(field, s, "penalty_box")
    if r and b then
      halves[b == b1 and 0 or 1] = r
      entries[#entries + 1] = { team, { x0 = r.x0, x1 = r.x1, z0 = r.z0, z1 = r.z1, cz = field.centre_z, sg = s, hz = field.half_z } }
    end
    parts[#parts + 1] = string.format("team %d %s %s", team, kind, r and string.format("x %.2f..%.2f z %.2f..%.2f", r.x0, r.x1, r.z0, r.z1) or "none")
  end
  for half, b in pairs({ [0] = b1, [1] = b2 }) do
    local r = halves[half]
    if not r then r = area_rect(ZONE.area, field, (b.cz - field.centre_z) >= 0 and 1 or -1, 0) end
    if r then entries[#entries + 1] = { ANY_FIRST + half, { x0 = r.x0, x1 = r.x1, z0 = r.z0, z1 = r.z1 } } end
  end
  local ok, err = pcall(VRFW.native.table_replace, BOX, nil, entries)
  filled = ok
  if not ok then
    warn("zone area: box table not written: " .. tostring(err))
    return
  end
  if field_logs < MAX_FIELD_LOGS then
    field_logs = field_logs + 1
    info(string.format("zone area: pitch half length %.2f centre z %.2f; box 0 %s, box 1 %s; attack signs %d / %d; user side %s; zone line %.2f; scale %.2f, margin %.1f m (+ extra: team 0 %.2f m, team 1 %.2f m); %s",
      field.half_z, field.centre_z, fmt_box(b1), fmt_box(b2), s0, s1, tostring(user), line, ZONE.scale, ZONE.margin, ex[0] or 0, ex[1] or 0, table.concat(parts, "; ")))
  end
end

local long_on = false

local function long_wanted()
  for _, f in ipairs(LONG_FLAGS) do
    local ok, v = pcall(VRFW.flag, f.flag)
    if ok and tonumber(v) and tonumber(v) ~= 0 then return true, f.flag end
  end
  return false
end

local function set_long(on, why)
  if on == long_on then return end
  for _, p in ipairs(LONG_PATCHES) do
    local ok, done = pcall(VRFW.patch.apply, p.name, on and p.on or p.off)
    if not ok or done ~= true then warn(string.format("long shots: %s %s: %s", p.name, on and "on" or "off", tostring(done))) end
  end
  long_on = on
  info("long shots: every shot move " .. (on and "ON" or "off") .. " (" .. why .. ")")
end

-- Reads the long-shot flags again after one of them may have changed (`why` names the event in the log).
local function long_check(why)
  local want, flag = long_wanted()
  if want ~= long_on then set_long(want, want and ("flag " .. flag .. ", " .. why) or ("flags off, " .. why)) end
end

-- which zone mods are on: a change (a live-toggle mod switched) picks the zone again at the next match start
local function zone_mods_on()
  local on = {}
  for _, d in ipairs(ZONE_DECLS) do on[#on + 1] = tostring(decl_applies(d)) end
  return table.concat(on, ",")
end
local zone_mods_seen = zone_mods_on()

-- the extra metres' state key prefixes the zone declarations name (state keys other scripts may change at any time)
local function extra_prefixes()
  local out, seen = {}, {}
  for _, d in ipairs(ZONE_DECLS) do
    local x = d.v.extra_state
    if type(x) == "string" and x ~= "" and not seen[x] then
      seen[x] = true
      out[#out + 1] = x
    end
  end
  return out
end

-- whether the extra metres changed since the box table was last built (no table yet counts as a change)
local function extras_changed()
  if not ZONE or not ZONE.extra then return false end
  if last_sig == nil then return true end
  local ex = extras()
  return ex[0] ~= last_sig[13] or ex[1] ~= last_sig[14]
end

-- The pitch, the attack signs, the zone line and the game objects change only with the soccer state (a match start, a
-- kick-off, a half, a goal): the zone is built again at every state change, not on a timer.
if #ZONE_DECLS > 0 then
  VRFW.on("match:state_enter", function(ev)
    if ZONE then refresh(ev) end
    return nil
  end)
end

-- The extra metres change only through VRFW.state.set: the zone is built again on their state:changed event, when the
-- running zone's extras differ from the box table's.
for _, prefix in ipairs(extra_prefixes()) do
  for t = 0, 1 do
    VRFW.on("state:changed:" .. prefix .. "." .. t, function()
      if ZONE and extras_changed() then refresh({ match = VRFW.match() }) end
      return nil
    end)
  end
end

-- A long-shot flag changed, however it was written (a script, a rule effect, a timed event: flag:changed fires for
-- every write that changes it): the flags are read again.
for _, f in ipairs(LONG_FLAGS) do
  VRFW.on("flag:changed:" .. f.flag, function()
    long_check("flag:changed")
    return nil
  end)
end

if #ZONE_DECLS > 0 or #LONG_FLAGS > 0 then
  VRFW.on("match:end", function()
    PUBLISHED = {}
    if ZONE then clear() end
    if #LONG_FLAGS > 0 then set_long(false, "match end") end
    return nil
  end)
  VRFW.on("match:start", function(ev)
    PUBLISHED = {}
    local seen = zone_mods_on()
    if seen ~= zone_mods_seen then
      zone_mods_seen = seen
      clear()
      chain_published = false
      pick_zone()
    end
    if ZONE then refresh(ev) end
    if #LONG_FLAGS > 0 then long_check("match start") end
    return nil
  end)
  VRFW.on("game:reset", function()
    PUBLISHED = {}
    if #LONG_FLAGS > 0 then set_long(false, "title") end
    return nil
  end)
end
