-- vrfw: order = 995, allow = ["effects", "flags"]
-- Team orders (VRFW.Match.TeamOrders, docs/framework/team-orders.md): two presses in open play give the user's team an
-- order, which lays its manual AI profiles on that team. Offline matches only.

local D = VRFW.declarations
local Live = VRFW.match.live

local info, warn = VRFW.logger("team_orders")

local IN_PLAY = Live.states().in_play
local BUTTONS = { "up", "down", "left", "right" }
local BUTTON_AT = { up = 1, down = 2, left = 3, right = 4 }
-- Feed numbers of an order's state and of the notice (docs/framework/team-orders.md).
local STATE_OF = { ready = 0, active = 1, launched = 1, wait = 2, offside_rule = 3, rival_ball = 4, own_ball = 5, none = 6 }

local SETS, BY_KEY = {}, {}
local USER, STATE = nil, -1

local function load_declarations()
  local schema, why = D.schema("VRFW.Match.TeamOrders")
  if not schema then
    warn(why)
    return
  end
  local decls = D.load(schema, warn)
  for _, d in ipairs(decls) do
    if d.entry == "TeamOrders" then
      local function number(path)
        local ok, v = pcall(VRFW.files.config, d.v.numbers .. "." .. path, d.mod)
        return ok and tonumber(v) or nil
      end
      local menu_s, notice_s = number("menu_s"), number("notice_s")
      if BY_KEY[d.key] then
        warn(string.format("%s: %s declared twice: the first one is kept", d.where, d.key))
      elseif not (menu_s and notice_s) then
        warn(string.format("%s: no number %s.menu_s / notice_s in the mod's config: left out", d.where, d.v.numbers))
      else
        local set = {
          key = d.key, option = d.v.option, number = number, menu_s = menu_s, notice_s = notice_s, off_while = d.v.off_while or {},
          actions = { up = d.v.up, down = d.v.down, left = d.v.left, right = d.v.right },
          groups = {}, by_button = {}, by_name = {}, buttons = {}, feed_key = "VRFW.team_orders." .. d.key,
          usable = false, open = nil, open_s = 0, notice = nil, left_s = 0, changed = true,
        }
        SETS[#SETS + 1] = set
        BY_KEY[set.key] = set
      end
    end
  end
  local function set_of(d)
    local key = d.v.set:find(".", 1, true) and d.v.set or (tostring(d.mod) .. "." .. d.v.set)
    if not BY_KEY[key] then warn(string.format("%s: set %s is not declared: left out", d.where, key)) end
    return BY_KEY[key]
  end
  for _, d in ipairs(decls) do
    local set = d.entry ~= "TeamOrders" and set_of(d) or nil
    if set and d.entry == "TeamOrderGroup" then
      local g = { name = d.v.group, button = d.v.button, kept = d.v.kept, layer = d.v.layer, orders = {}, normal = nil, active = nil }
      if set.by_button[g.button] or set.by_name[g.name] then
        warn(string.format("%s: group %s: its name or its button is taken: left out", d.where, g.name))
      else
        set.by_button[g.button], set.by_name[g.name] = g, g
        set.groups[#set.groups + 1] = g
      end
    elseif set and d.entry == "TeamOrderButton" then
      set.buttons[#set.buttons + 1] = { command = d.v.command, with = d.v.with, orders = d.v.during == "orders" }
    end
  end
  for _, d in ipairs(decls) do
    local set = d.entry == "TeamOrder" and set_of(d) or nil
    if set then
      local g = set.by_name[d.v.group]
      local o = {
        name = d.v.order, button = d.v.button,
        label = VRFW.crc32(d.v.label), profiles = d.v.profiles or {}, offside_rule = d.v.offside_rule, ball = d.v.ball,
        duration_s = set.number(d.v.order .. ".duration_s"), cooldown_s = set.number(d.v.order .. ".cooldown_s"), left_s = 0, wait_s = 0,
      }
      if not g then
        warn(string.format("%s: order %s: no group %s: left out", d.where, o.name, d.v.group))
      elseif g.orders[o.button] then
        warn(string.format("%s: order %s: %s of %s is taken: left out", d.where, o.name, o.button, g.name))
      elseif not g.kept and not (o.duration_s and o.cooldown_s) then
        warn(string.format("%s: order %s: no duration_s / cooldown_s in the mod's config: left out", d.where, o.name))
      else
        g.orders[o.button] = o
        if g.kept and d.v.default then g.normal, g.active = o, o end
      end
    end
  end
  for _, set in ipairs(SETS) do table.sort(set.groups, function(a, b) return a.layer < b.layer end) end
end

-- Whether the set's option row is on; the answer is kept until option:changed names the row or a match starts.
local function option_on(set)
  if set.option == "" then return true end
  if set.option_kept ~= nil then return set.option_kept end
  local ok, v = pcall(VRFW.option, set.option)
  if not ok then return true end
  set.option_kept = v == nil or v == true or (tonumber(v) or 0) ~= 0
  return set.option_kept
end

local function offline(set)
  return option_on(set) and not VRFW.online_play()
end

-- The orders may be given now: an offline match in open play, none of the set's other buttons held.
local function usable(set)
  if STATE ~= IN_PLAY or USER == nil or not offline(set) then return false end
  for _, command in ipairs(set.off_while) do
    if VRFW.ai.input.on(command) then return false end
  end
  return true
end

-- Why `o` cannot be launched now: a word of STATE_OF and its log text; nil = it can.
local function refusal(o)
  if o.wait_s > 0 then return "wait", string.format("wait %d s", math.ceil(o.wait_s)) end
  if o.offside_rule and not VRFW.ai.offside_rule() then return "offside_rule", "the match calls no offside" end
  if o.ball ~= "any" then
    local _, team = VRFW.ai.ball()
    if team ~= nil and (team == USER) ~= (o.ball == "own") then
      if o.ball == "own" then return "rival_ball", "the other team has the ball" end
      return "own_ball", "your team has the ball"
    end
  end
  return nil
end

-- Publishes the set's feed: the open group's button, the four groups' orders, the notice (the list's order is in the doc).
local function publish(set)
  set.changed = false
  local feed, n = {}, 1
  feed[1] = set.open and BUTTON_AT[set.open.button] or set.usable and 0 or -1
  for _, gb in ipairs(BUTTONS) do
    local g = set.by_button[gb]
    for _, ob in ipairs(BUTTONS) do
      local o = g and g.orders[ob]
      local state = not o and "none" or g.active == o and "active" or refusal(o) or "ready"
      feed[n + 1], feed[n + 2], feed[n + 3] = STATE_OF[state], o and math.ceil(o.wait_s) or 0, o and o.label or 0
      n = n + 3
    end
  end
  for i = 1, 3 do feed[n + i] = set.notice and set.notice[i] or 0 end
  VRFW.menu_feed.set(set.feed_key, feed)
end

-- Lays the profiles of the set's active orders on the user's team, the groups in layer order.
local function lay(set)
  local names = {}
  for _, g in ipairs(set.groups) do
    for _, p in ipairs(g.active and g.active.profiles or {}) do names[#names + 1] = p end
  end
  local laid, why = VRFW.ai.overlay_profiles("user", names)
  if laid == nil then warn(string.format("%s: the orders are not laid: %s", set.key, tostring(why))) end
  return laid ~= nil
end

-- Tells the rules and the passives which orders run: the flag <set key>.<order> of each one but the normal ones, then one
-- signal when any changed.
local function tell(set)
  local changed = false
  for _, g in ipairs(set.groups) do
    for _, o in pairs(g.orders) do
      local on = g.active == o and o ~= g.normal
      if on ~= (o.told == true) then
        o.told, changed = on, true
        if on then VRFW.set_flag(set.key .. "." .. o.name) else VRFW.clear_flag(set.key .. "." .. o.name) end
      end
    end
  end
  if changed then VRFW.signal("VRFW.team_orders.changed") end
end

local function ended(g, o)
  if #o.profiles > 0 then info(string.format("%s/%s ended", g.name, o.name)) end
end

-- Tells the menus for a moment what an order answered.
local function notice(set, g, o, word)
  set.notice, set.left_s, set.changed = { BUTTON_AT[g.button], BUTTON_AT[o.button], STATE_OF[word] }, set.notice_s, true
end

local function give(set, g, o)
  local word, text = refusal(o)
  if word then
    info(string.format("%s/%s refused (%s)", g.name, o.name, text))
    notice(set, g, o, word)
    return
  end
  local before = g.active
  if g.kept and before == o then
    notice(set, g, o, "active")
    return
  end
  g.active = o
  if not lay(set) then
    g.active = before
    return
  end
  if before then
    before.left_s = 0
    ended(g, before)
  end
  if not g.kept then o.left_s, o.wait_s = o.duration_s, o.cooldown_s end
  tell(set)
  info(string.format("%s/%s launched", g.name, o.name))
  notice(set, g, o, "launched")
end

local function close(set)
  if set.open then set.open, set.changed = nil, true end
end

-- A press of a direction: the first opens its group, the second gives the order there.
local function press(set, button, ev)
  if ev.edge ~= "press" or USER == nil or ev.team ~= USER or not usable(set) then return end
  local g = set.open
  if g then
    close(set)
    if g.orders[button] then give(set, g, g.orders[button]) end
  elseif set.by_button[button] then
    set.open, set.open_s, set.changed = set.by_button[button], set.menu_s, true
  end
end

-- Every order over, every wait over, the kept groups back to their normal order.
local function reset(set)
  close(set)
  for _, g in ipairs(set.groups) do
    if g.active and g.active ~= g.normal then ended(g, g.active) end
    g.active = g.normal
    for _, o in pairs(g.orders) do o.left_s, o.wait_s = 0, 0 end
  end
  set.usable, set.notice, set.changed = false, nil, true
  tell(set)
end

-- One frame: whether the orders may be given, the open menu's and the notice's time, the one shot order's time (open play
-- only) and the waits (live play).
local function step(set, match, dt)
  local now = usable(set)
  if now ~= set.usable then set.usable, set.changed = now, true end
  if set.open then
    set.open_s = set.open_s - dt
    if set.open_s <= 0 or not now then close(set) end
  end
  if set.notice then
    set.left_s = set.left_s - dt
    if set.left_s <= 0 then set.notice, set.changed = nil, true end
  end
  local live = Live.live_time_step(match) > 0
  for _, g in ipairs(set.groups) do
    if not g.kept then
      local o = g.active
      if o and STATE == IN_PLAY then
        o.left_s = o.left_s - dt
        if o.left_s <= 0 then
          g.active = nil
          lay(set)
          tell(set)
          ended(g, o)
          set.changed = true
        end
      end
      for _, w in pairs(g.orders) do
        if live and w.wait_s > 0 then
          local before = math.ceil(w.wait_s)
          w.wait_s = math.max(0, w.wait_s - dt)
          -- the seconds are news only while a menu shows them
          if math.ceil(w.wait_s) ~= before and (set.open or set.notice or w.wait_s == 0) then set.changed = true end
        end
      end
    end
  end
  if set.changed then publish(set) end
end

load_declarations()
if #SETS == 0 then return end

-- A shared empty frame for a tick without match data (read only; no new table per frame).
local NO_MATCH = {}

VRFW.on("frame:tick", function(ev)
  local match = ev.match or NO_MATCH
  STATE = tonumber(match.soccer_state) or -1
  if match.user_team ~= nil and match.user_team ~= USER then
    USER = match.user_team
    for _, set in ipairs(SETS) do reset(set) end
  end
  local dt = tonumber(match.dt) or 0
  for _, set in ipairs(SETS) do step(set, match, dt) end
  return nil
end)

-- The match AI starts and ends each match with no overlay: only the script's own state goes back.
for _, event in ipairs({ "match:start", "match:end" }) do
  VRFW.on(event, function()
    for _, set in ipairs(SETS) do
      set.option_kept = nil
      reset(set)
      publish(set)
    end
    STATE = -1
    return nil
  end)
end

VRFW.on("option:changed", function(ev)
  for _, set in ipairs(SETS) do
    if set.option == ev.key then set.option_kept = nil end
    if set.option == ev.key and not option_on(set) then
      reset(set)
      if VRFW.in_match() and USER ~= nil then lay(set) end
      publish(set)
    end
  end
  return nil
end)

-- The other team wins the ball: the orders that need it on one side change their state.
VRFW.on("match:possession", function()
  for _, set in ipairs(SETS) do set.changed = true end
  return nil
end)

for _, set in ipairs(SETS) do
  for button, action in pairs(set.actions) do
    VRFW.on("input:action:" .. action, function(ev) press(set, button, ev) return nil end)
  end
  for _, b in ipairs(set.buttons) do
    VRFW.on("input:press:" .. b.command, function()
      local now = b.orders and usable(set) or (not b.orders and not offline(set))
      if now and VRFW.ai.input.on(b.with) then return { block = true } end
      return nil
    end)
  end
end
