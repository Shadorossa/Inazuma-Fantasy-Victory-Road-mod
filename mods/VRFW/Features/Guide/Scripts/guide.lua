-- vrfw: order = 865
-- The new-player guide, script side (docs/framework/guide.md): the VRFW.Menu.Guide declarations of the active mods (the
-- stops, the tour that asks the question, the host who speaks), what the player has seen, and the contents of the
-- window. Menus live in other Lua VMs: they ask here what to show (VRFW.guide, Features/Guide/Patches/all/
-- 098_guide.lua) and the window (Features/Guide/Menus/guide) reads its contents back.
--- Internal: The guide's service of the script VM, answered by the CMND_VRFW_GUIDE_* commands.
VRFW.guides = VRFW.guides or {}

local info, warn = VRFW.logger("guide")

local TYPE = "VRFW.Menu.Guide"
local NAME = "guide"                 -- [config.guide] of VRFW's options.toml, and the window's screen art
local SAVE_KEY = "guide"             -- the global save's { on, seen = { stop key = true } }; none = never asked

local declared = nil                 -- { stops = { menu = { stop, ... } }, tour, host }: read once
local state = nil                    -- the saved table; false = the question was never answered
local visits = {}                    -- menu -> { count, shown } of this session: `shown` = stops of the visit, asked
local current = nil                  -- what the window shows: { stop | ask, point }

local function layout()
  local L = VRFW.config(NAME, {})
  return type(L) == "table" and L or {}
end

local function key_of(d)
  return d.mod .. "." .. d.v.id
end

local function read_declarations()
  local out = {stops = {}, tour = nil, host = nil}
  local schema, why = VRFW.declarations.schema(TYPE)
  if not schema then
    warn(TYPE .. ": no schema: " .. tostring(why))
    return out
  end
  local hosts, total = {}, 0
  for _, d in ipairs(VRFW.declarations.load(schema, warn)) do
    local key = key_of(d)
    if d.entry == "Host" then
      hosts[key] = d.v
    elseif d.entry == "Tour" then
      out.tour = d.v
    else
      local list = out.stops[d.v.menu] or {}
      out.stops[d.v.menu] = list
      list[#list + 1] = {key = key, v = d.v, live = d.live, place = #list}
      total = total + 1
    end
  end
  for _, list in pairs(out.stops) do
    table.sort(list, function(a, b)
      if a.v.order ~= b.v.order then return a.v.order < b.v.order end
      return a.place < b.place
    end)
  end
  if out.tour ~= nil then
    out.host = hosts[out.tour.host]
    if out.host == nil then
      warn("the tour's host " .. tostring(out.tour.host) .. " is not declared: no guide")
    end
  end
  info(string.format("%d stop(s), host %s", total, out.host ~= nil and out.tour.host or "none"))
  return out
end

local function declarations()
  declared = declared or read_declarations()
  return declared
end

local function saved()
  if state == nil then
    local got = VRFW.save.global_get(SAVE_KEY)
    state = type(got) == "table" and {on = got.on == true, seen = type(got.seen) == "table" and got.seen or {}} or false
  end
  return state
end

local function keep(new)
  state = new
  VRFW.save.global_set(SAVE_KEY, new)
end

-- The words of a comma separated list as a set.
local function set_of(list)
  local out = {}
  for word in tostring(list or ""):gmatch("[^,]+") do out[word] = true end
  return out
end

--- CMND_VRFW_GUIDE_NEXT(menu, opened, moments, passed): what the guide shows now in `menu`: the question, or the first
--- stop not seen yet whose moment came. `opened` = the menu has just come up (a new visit); `moments` / `passed` = the
--- moments heard and the stops whose place is not on screen, comma separated. nil = nothing.
function VRFW.guides.next(menu, opened, moments, passed)
  local D = declarations()
  if D.host == nil then return nil end
  local visit = visits[menu] or {count = 0, shown = 0}
  visits[menu] = visit
  if opened == true then
    visit.count, visit.shown, visit.asked = visit.count + 1, 0, false
  end
  if VRFW.online_play() then return nil end
  local s = saved()
  if not s then
    if menu ~= D.tour.menu or visit.asked then return nil end
    return {ask = true, skip = D.tour.skip}
  end
  if not s.on or visit.shown >= (tonumber(layout().stops_per_visit) or 0) then return nil end
  local heard, out = set_of(moments), set_of(passed)
  for _, stop in ipairs(D.stops[menu] or {}) do
    local v = stop.v
    if VRFW.mod_is_on_now(stop.live) and not s.seen[stop.key] and not out[stop.key] and visit.count >= v.visit and (v.on == "" or heard[v.on]) then
      return {stop = stop.key, find = v.find, arg = v.arg}
    end
  end
  return nil
end

local function stop_of(menu, key)
  for _, stop in ipairs(declarations().stops[menu] or {}) do
    if stop.key == key then return stop end
  end
  return nil
end

--- CMND_VRFW_GUIDE_SHOW(menu, stop, left, top, width, height, slant): the contents of the next window: stop `stop` of
--- `menu`, or the question when it is empty; the place pointed at (no `left`: none). Answers the window's menu name.
function VRFW.guides.show(menu, key, left, top, width, height, slant)
  local D, name = declarations(), layout().menu
  local stop = key ~= "" and stop_of(menu, key) or nil
  if D.host == nil or type(name) ~= "string" or (key ~= "" and stop == nil) then return nil end
  local visit = visits[menu]
  if visit ~= nil then
    if stop ~= nil then visit.shown = visit.shown + 1 else visit.asked = true end
  end
  current = {stop = stop}
  if type(left) == "number" and type(top) == "number" and type(width) == "number" and type(height) == "number" then
    current.point = {left = left, top = top, width = width, height = height, slant = tonumber(slant) or 0}
  end
  info("show " .. (stop ~= nil and stop.key or "the question") .. " in " .. tostring(menu))
  return name
end

--- CMND_VRFW_GUIDE_WINDOW(): { layout, art, host = { name, poses, size, margin }, lines = { { pose, text } }, point, ask =
--- { yes, no, after_no, after_pose } for the question }; nil when no window was set. The stop counts as seen from here.
function VRFW.guides.window()
  if current == nil then
    warn("window: nothing to show")
    return nil
  end
  local D, stop = declarations(), current.stop
  local out = {layout = layout(), art = NAME, point = current.point, host = {name = D.host.name, poses = D.host.poses,
    width = D.host.size[1], height = D.host.size[2], margin = D.host.margin}}
  if stop ~= nil then
    out.lines = stop.v.lines
    local s = saved()
    if s then
      s.seen[stop.key] = true
      keep(s)
    end
  else
    local t = D.tour
    out.lines = {{pose = t.pose, text = t.ask}}
    out.ask = {yes = t.yes, no = t.no, after_no = t.after_no, after_pose = t.after_pose}
  end
  current = nil
  return out
end

--- CMND_VRFW_GUIDE_SET(on): turns the guide on or off; turned on again it starts from its first stop.
function VRFW.guides.set(on)
  local wanted, s = on == 1 or on == true, saved()
  if wanted and s and s.on then return true end
  keep({on = wanted, seen = (s and not wanted) and s.seen or {}})
  info(wanted and "on" or "off")
  return true
end

--- CMND_VRFW_GUIDE_GET(): 1 while the guide is on, else 0.
function VRFW.guides.get()
  local s = saved()
  return s and s.on and 1 or 0
end
