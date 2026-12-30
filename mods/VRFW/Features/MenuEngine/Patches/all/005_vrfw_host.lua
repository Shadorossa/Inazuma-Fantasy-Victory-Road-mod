-- lua_patch.scope: every (the host API every patch file calls)

local VERSION = 1
local host = VRFW.host
if type(host) ~= "table" then
  host = {}
  --- The menu host: hook a game menu's points and commands without editing its file. Safe at load.
  VRFW.host = host
end

--- Internal: snapshot of the retail global functions captured before wrapping.
host.retail = host.retail or {}
for k, v in next, _ENV do
  if type(v) == "function" and type(k) == "string" and host.retail[k] == nil then
    host.retail[k] = v
  end
end

--- Internal: The OnInit installers (VRFW.host.install_at_init) of this script object's patch run, wrapped on OnInit
--- when the host settles (after every patch file): a later patch file that emits OnInit again (a graft's redefined
--- function) would drop a wrapper set while the files run. Nil outside a patch run (an installer then wraps at once).
host.init_installs = {}

if (host.version or 0) >= VERSION then
  return
end
--- Internal: host version string.
host.version = VERSION

local function get_global(name)
  if not name:find(".", 1, true) then
    return _ENV[name]
  end
  local value = _ENV
  for part in name:gmatch("[^.]+") do
    if type(value) ~= "table" then
      return nil
    end
    value = value[part]
  end
  return value
end

local function set_global(name, value)
  local dot = name:match("^.*()%.")
  if dot == nil then
    _ENV[name] = value
    return
  end
  local parent = get_global(name:sub(1, dot - 1))
  if type(parent) == "table" then
    parent[name:sub(dot + 1)] = value
  end
end

local DEBUG_LIBRARY = VRFW.debug
local LOG = VRFW.commands.VRFW_LOG
local pack, unpack = table.pack, table.unpack

--- Return value of a command hook that stops the call (the game's command does not run). Safe at load.
host.HALT = host.HALT or setmetatable({}, { __tostring = function() return "VRFW.host.HALT" end })
--- Internal: registry of the hooks by command.
host.reg = host.reg or {}
--- Advanced: Per-menu host records, keyed by menu stem.
host.hosts = host.hosts or {}
--- Internal: map of hook ids to their registrations.
host.ids = host.ids or {}
--- Internal: running sequence counter of hook registrations.
host.seq = host.seq or 0
--- Internal: generation counter of host settings.
host.gen = host.gen or 0
--- Internal: queued notes about the host state.
host.notes = host.notes or {}
--- Internal: set of notes already logged.
host.noted = host.noted or {}

local PHASES = { before = true, after = true, around = true, edit = true, item = true }
local CALLS = { before = true, after = true, around = true }   -- phases that hook a global function
local hook_point                -- (host, function name, create): defined with the hosts below

local function list_of(v)
  if v == nil then
    return {}
  elseif type(v) == "string" then
    return { v }
  elseif type(v) == "table" then
    return v
  end
  host.note("host", "a list of handler ids or a string expected")
  return {}
end

local function refuse(stem, why)
  host.note(tostring(stem), why)
  return false, why
end

--- VRFW.host.note(stem, text): logs text once per menu stem. Safe at load.
function host.note(stem, text)
  local key = tostring(stem) .. "|" .. text
  if host.noted[key] then
    return
  end
  host.noted[key] = true
  host.notes[#host.notes + 1] = { tostring(stem), text }
  host.flush()
end

--- Internal: Writes the pending notes to the log; does nothing before the engine is up.
function host.flush()
  if #host.notes == 0 or type(funcLuaCommand) ~= "function" then
    return
  end
  local pending_notes = host.notes
  host.notes = {}
  for _, note in ipairs(pending_notes) do
    pcall(funcLuaCommand, LOG, "vrfw_host", note[1], note[2])
  end
end

local function caller_mod()
  local patch_file = VRFW.patch and VRFW.patch.file
  return type(patch_file) == "string" and patch_file:match("^mods/([^/]+)/") or nil
end

--- VRFW.host.on(stem, point, spec): runs spec.fn at a point ("OnInit", "Step"...) of menu `stem`; the same stem, point and id replace it. spec.hosted_only = true: a handler an every-menu patch puts on the script it runs in, dropped without a note where that script has no framework host. Returns the entry, or false and why. Safe at load.
function host.on(stem, point, spec)
  if type(stem) ~= "string" or type(point) ~= "string" or type(spec) ~= "table" then
    return refuse(stem, "VRFW.host.on(stem, point, spec): strings and a table expected")
  end
  local id = spec.id
  if type(id) ~= "string" or not id:find(".", 1, true) then
    return refuse(stem, "VRFW.host.on: " .. stem .. ":" .. point .. ": spec.id must be \"<mod>.<name>\"")
  end
  local phase = spec.phase or (point == "@edit" and "edit") or "around"
  if not PHASES[phase] then
    return refuse(stem, "VRFW.host.on: " .. id .. ": phase must be before, after or around")
  end
  if phase ~= "item" and type(spec.fn) ~= "function" then
    return refuse(stem, "VRFW.host.on: " .. id .. ": spec.fn must be a function")
  end
  local points_of_stem = host.reg[stem]
  if points_of_stem == nil then
    points_of_stem = {}
    host.reg[stem] = points_of_stem
  end
  local list = points_of_stem[point]
  if list == nil then
    list = {}
    points_of_stem[point] = list
  end
  local entry
  for _, existing in ipairs(list) do
    if existing.id == id and existing.phase == phase then
      entry = existing
      break
    end
  end
  if entry == nil then
    host.seq = host.seq + 1
    entry = { seq = host.seq }
    list[#list + 1] = entry
  end
  entry.id, entry.phase, entry.fn, entry.value = id, phase, spec.fn, spec.value
  entry.stem, entry.point, entry.mod = stem, point, id:match("^(.-)%.[^.]*$")
  entry.priority = tonumber(spec.priority) or 0
  entry.after, entry.before, entry.requires = list_of(spec.after), list_of(spec.before), list_of(spec.requires)
  entry.from = caller_mod()
  entry.script = host.script()
  entry.create = spec.create == true
  entry.hosted_only = spec.hosted_only == true
  host.ids[id], host.ids[entry.mod] = true, true
  host.gen = host.gen + 1
  local menu_host = host.hosts[stem]
  if menu_host ~= nil and CALLS[phase] then
    hook_point(menu_host, point, entry.create)
  end
  return entry
end

--- Internal: Remove a handler (every phase of that id on that point).
function host.off(stem, point, id)
  local list = host.reg[stem] and host.reg[stem][point]
  if list == nil then
    return
  end
  for i = #list, 1, -1 do
    if list[i].id == id then
      table.remove(list, i)
    end
  end
  host.gen = host.gen + 1
end

--- VRFW.host.add(stem, list, item): adds an item to a named list of a menu host. Returns as VRFW.host.on. Safe at load.
function host.add(stem, list, item)
  if type(item) ~= "table" then
    return refuse(stem, "VRFW.host.add(stem, list, item): a table expected")
  end
  local spec = {}
  for k, v in pairs(item) do
    spec[k] = v
  end
  spec.phase = "item"
  return host.on(stem, list, spec)
end

--- Internal: A handler id (or a whole mod) is registered somewhere in this VM.
function host.has(ref)
  return host.ids[ref] == true
end

local function matches(ref, entry)
  return ref == entry.id or ref == entry.mod
end

--- Internal: The live handlers of a point and phase, in run order.
function host.order(stem, point, phase)
  local live = {}
  for _, entry in ipairs((host.reg[stem] and host.reg[stem][point]) or {}) do
    if entry.phase == phase then
      local ok = true
      for _, required_id in ipairs(entry.requires) do
        if not host.has(required_id) then
          ok = false
          host.note(stem, entry.id .. " (" .. point .. ") does not run: requires " .. required_id .. ", which is not registered")
        end
      end
      if ok then
        live[#live + 1] = entry
      end
    end
  end
  table.sort(live, function(left, right)
    if left.priority ~= right.priority then
      return left.priority < right.priority
    end
    return left.seq < right.seq
  end)
  local count = #live
  if count < 2 then
    return live
  end
  local runs_before, in_degree = {}, {}
  for i = 1, count do
    runs_before[i], in_degree[i] = {}, 0
  end
  local function edge(earlier, later)
    if not runs_before[earlier][later] then
      runs_before[earlier][later] = true
      in_degree[later] = in_degree[later] + 1
    end
  end
  for i = 1, count do
    local entry = live[i]
    for j = 1, count do
      if i ~= j then
        for _, ref in ipairs(entry.after) do
          if matches(ref, live[j]) then
            edge(j, i)
          end
        end
        for _, ref in ipairs(entry.before) do
          if matches(ref, live[j]) then
            edge(i, j)
          end
        end
      end
    end
  end
  local out, done = {}, {}
  for _ = 1, count do
    local pick
    for i = 1, count do
      if not done[i] and in_degree[i] == 0 then
        pick = i
        break
      end
    end
    if pick == nil then
      for i = 1, count do       -- a cycle: the rest in priority order
        if not done[i] then
          pick = i
          host.note(stem, point .. ": after / before cycle around " .. live[i].id .. ": rest in priority order")
          break
        end
      end
      in_degree[pick] = 0
    end
    done[pick] = true
    out[#out + 1] = live[pick]
    for j in pairs(runs_before[pick]) do
      in_degree[j] = in_degree[j] - 1
    end
  end
  return out
end

--- Internal: The values of a host's named list in order (item.value, or the item spec when it has none).
function host.items(stem, list)
  local out = {}
  for _, entry in ipairs(host.order(stem, list, "item")) do
    out[#out + 1] = entry.value ~= nil and entry.value or entry
  end
  return out
end

local function failed(stem, entry, err)
  host.note(stem, entry.id .. " (" .. entry.point .. ", " .. entry.phase .. ") failed: " .. tostring(err))
end

local function call_under_rehooked(point_record, callee, ...)
  local running_coroutine = coroutine.running()
  local inside = point_record.inside
  inside[running_coroutine] = (inside[running_coroutine] or 0) + 1
  local results = pack(pcall(callee, ...))
  local depth = inside[running_coroutine] - 1
  inside[running_coroutine] = depth > 0 and depth or nil
  if not results[1] then
    error(results[2], 0)
  end
  return unpack(results, 2, results.n)
end

local function build(menu_host, point_record)
  local cache = { gen = host.gen, before = host.order(menu_host.stem, point_record.name, "before"), after = host.order(menu_host.stem, point_record.name, "after") }
  local next_handler = function(...)
    local previous = point_record.prev
    if previous ~= nil then
      if point_record.inside ~= nil then
        return call_under_rehooked(point_record, previous, ...)
      end
      return previous(...)
    end
  end
  local around = host.order(menu_host.stem, point_record.name, "around")
  for i = #around, 1, -1 do
    local around_function, inner = around[i].fn, next_handler
    next_handler = function(...)
      return around_function(inner, ...)
    end
  end
  cache.entry = next_handler
  point_record.cache = cache
  return cache
end

local function edit(menu_host)
  menu_host.egen = host.gen
  host.flush()
  for _, entry in ipairs(host.order(menu_host.stem, "@edit", "edit")) do
    if not menu_host.done[entry] then
      menu_host.done[entry] = true
      local ok, err = pcall(entry.fn, menu_host.L, menu_host)
      if not ok then
        failed(menu_host.stem, entry, err)
      end
    end
  end
  if not menu_host.listed then
    menu_host.listed = true
    for name, list_spec in pairs(menu_host.lists) do
      if type(list_spec.apply) == "function" then
        local items = {}
        for _, entry in ipairs(host.order(menu_host.stem, name, "item")) do
          items[#items + 1] = { id = entry.id, mod = entry.mod, value = entry.value }
        end
        local ok, err = pcall(list_spec.apply, items, menu_host.L, menu_host)
        if not ok then
          host.note(menu_host.stem, "list " .. name .. ": apply failed: " .. tostring(err))
        end
      end
    end
  end
  for point, list in pairs(host.reg[menu_host.stem] or {}) do
    local first = list[1]
    if first ~= nil and point ~= "@edit" then
      local point_record = menu_host.points[point]
      if point_record == nil and menu_host.lists[point] == nil and CALLS[first.phase] then
        host.note(menu_host.stem, point .. " was never hooked: " .. first.id .. " never runs")
      elseif point_record ~= nil and point_record.dispatch == nil then
        host.note(menu_host.stem, point .. " is not defined in this script: " .. first.id .. " never runs")
      end
    end
  end
end

-- A `before` handler's outcome: ok, its first answer, and its other answers, packed only after a HALT that has some (no table per call otherwise).
local function before_outcome(ok, first, ...)
  if ok and first == host.HALT and select("#", ...) > 0 then
    return ok, first, pack(...)
  end
  return ok, first, nil
end

local function make_dispatch(menu_host, point_record)
  return function(...)
    if point_record.inside ~= nil and point_record.inside[coroutine.running()] ~= nil then
      if not point_record.looped then
        point_record.looped = true
        host.note(menu_host.stem, point_record.name .. ": the function the host hooked again calls the host's dispatcher (a wrapper over it): "
          .. "that call goes on with the function the host called before it hooked again (one level down per call, no loop)")
      end
      -- each re-entry goes one hook level down: the function the host called before the latest re-hook, then the one before it
      local under = point_record.chain[#point_record.chain - point_record.inside[coroutine.running()] + 1]
      if not under then
        return
      end
      return call_under_rehooked(point_record, under, ...)
    end
    if menu_host.egen ~= host.gen then
      edit(menu_host)
    end
    local cache = point_record.cache
    if cache == nil or cache.gen ~= host.gen then
      cache = build(menu_host, point_record)
    end
    local before, after = cache.before, cache.after
    if before[1] == nil and after[1] == nil then
      return cache.entry(...)
    end
    for i = 1, #before do
      local entry = before[i]
      local ok, first, rest = before_outcome(pcall(entry.fn, ...))
      if not ok then
        failed(menu_host.stem, entry, first)
      elseif first == host.HALT then
        if rest == nil then
          return
        end
        return unpack(rest, 1, rest.n)
      end
    end
    if after[1] == nil then
      return cache.entry(...)
    end
    local results = pack(cache.entry(...))
    for i = 1, #after do
      local entry = after[i]
      local ok, err = pcall(entry.fn, results, ...)
      if not ok then
        failed(menu_host.stem, entry, err)
      end
    end
    return unpack(results, 1, results.n)
  end
end

--- Internal: wrapper -> the function it calls, for every global wrapper made through the host (weak keys: a dropped wrapper leaves).
host.wrapper_of = host.wrapper_of or setmetatable({}, { __mode = "k" })

--- VRFW.host.record_wrapper(wrapper, previous): records that function `wrapper`, set on a global by a patch, calls `previous`; the host then knows its dispatcher still runs under it (a global wrapped without a record is a replacement, and the host hooks again over it). Answers wrapper. Safe at load.
function host.record_wrapper(wrapper, previous)
  if type(wrapper) == "function" and type(previous) == "function" and not rawequal(wrapper, previous) then
    host.wrapper_of[wrapper] = previous
  end
  return wrapper
end

--- VRFW.host.chain(name, make): global function `name` becomes make(previous), recorded as a wrapper of it (host.record_wrapper). Returns true, or false and why. Safe at load.
function host.chain(name, make)
  local previous = get_global(name)
  if type(previous) ~= "function" then
    return false, tostring(name) .. " is not defined in this script"
  end
  set_global(name, host.record_wrapper(make(previous), previous))
  return true
end

--- Internal: True when function `fn` is `dispatch` or a chain of recorded wrappers ending at it (host.record_wrapper): an exact answer, no search.
function host.runs_over(fn, dispatch)
  local seen = {}
  while fn ~= nil and not seen[fn] do
    if rawequal(fn, dispatch) then
      return true
    end
    seen[fn] = true
    fn = host.wrapper_of[fn]
  end
  return false
end
local runs_over = host.runs_over

local FRAME_ENTRY = { Step = "PostStep", PostStep = "Step" }

local function global_of(menu_host, point_record)
  if point_record.global ~= nil then
    return point_record.global
  end
  local other = FRAME_ENTRY[point_record.name]
  if other ~= nil and not point_record.create and type(get_global(point_record.name)) ~= "function" and type(get_global(other)) == "function" then
    point_record.global = other
    host.note(menu_host.stem, point_record.name .. " is not defined in this script: its handlers run from " .. other .. " (the per-frame entry)")
    return other
  end
  return point_record.name
end

local function install(menu_host, point_record)
  local name = global_of(menu_host, point_record)
  local cur = get_global(name)
  if point_record.dispatch ~= nil and runs_over(cur, point_record.dispatch) then
    return
  end
  if type(cur) ~= "function" then
    if not point_record.create then
      return                    -- not in this script: nothing to hook
    end
    cur = nil
  end
  if point_record.dispatch ~= nil then
    host.note(menu_host.stem, point_record.name .. " was replaced after the host hooked it: hooked again over the new function")
    -- every re-hook keeps the function the host called until now: a wrapper over the dispatcher that calls back in
    -- goes on with it, never with an older copy the script has since redefined
    point_record.chain = point_record.chain or {}
    point_record.chain[#point_record.chain + 1] = point_record.prev or false   -- false: a created point had nothing under it
    point_record.inside = point_record.inside or {}
  end
  point_record.prev = cur
  point_record.dispatch = point_record.dispatch or make_dispatch(menu_host, point_record)
  set_global(name, point_record.dispatch)
end

local function holder(searched, wanted_upvalues, debug_library, depth, seen)
  if type(searched) ~= "function" or depth > 3 or seen[searched] then
    return nil
  end
  seen[searched] = true
  local upvalue_count = 0
  while debug_library.getupvalue(searched, upvalue_count + 1) ~= nil do
    upvalue_count = upvalue_count + 1
  end
  if upvalue_count == wanted_upvalues then
    return searched
  end
  for i = 1, upvalue_count do
    local _, upvalue_value = debug_library.getupvalue(searched, i)
    local found = holder(upvalue_value, wanted_upvalues, debug_library, depth + 1, seen)
    if found ~= nil then
      return found
    end
  end
  return nil
end

local function promoted(searched, local_name, names, debug_library, depth, seen)
  if type(searched) ~= "function" or depth > 4 or seen[searched] then
    return nil
  end
  seen[searched] = true
  local have, match_index, i = {}, nil, 1
  while true do
    local upvalue_name, upvalue_value = debug_library.getupvalue(searched, i)
    if upvalue_name == nil then
      break
    end
    have[upvalue_name] = true
    if upvalue_name == local_name then
      match_index = i
    end
    i = i + 1
  end
  if match_index ~= nil then
    local all = true
    for _, wanted_name in ipairs(names) do
      if not have[wanted_name] then
        all = false
        break
      end
    end
    if all then
      return searched, match_index
    end
  end
  for j = 1, i - 1 do
    local _, upvalue_value = debug_library.getupvalue(searched, j)
    local found, found_index = promoted(upvalue_value, local_name, names, debug_library, depth + 1, seen)
    if found ~= nil then
      return found, found_index
    end
  end
  return nil
end

local function make_locals(menu_host)
  local found = {}
  local names_of = nil   -- retail function name -> the map's locals it captures
  local function names(function_name)
    if names_of == nil then
      names_of = {}
      for name, local_spec in pairs(menu_host.map) do
        local locals_of_function = names_of[local_spec[1]] or {}
        locals_of_function[#locals_of_function + 1] = name
        names_of[local_spec[1]] = locals_of_function
      end
    end
    return names_of[function_name] or {}
  end
  local function locate(local_name)
    local map_entry = menu_host.map[local_name]
    local debug_library = DEBUG_LIBRARY or VRFW.debug
    if map_entry == nil or debug_library == nil then
      return nil
    end
    local point_record = menu_host.points[map_entry[1]]
    local top, under = get_global(map_entry[1]), point_record ~= nil and point_record.dispatch ~= nil and point_record.prev or nil
    local cached = found[local_name]
    if cached == nil or cached.top ~= top or cached.under ~= under then
      local seen = {}
      local closure, upvalue_index = promoted(under, local_name, names(map_entry[1]), debug_library, 0, seen)
      if closure == nil then
        closure, upvalue_index = promoted(top, local_name, names(map_entry[1]), debug_library, 0, seen)
      end
      local how = "promoted"
      if closure == nil then
        closure, upvalue_index, how = holder(host.retail[map_entry[1]] or get_global(map_entry[1]), map_entry[3], debug_library, 0, {}), map_entry[2], "retail"
      end
      if closure == nil then
        host.note(menu_host.stem, "local " .. tostring(local_name) .. ": " .. tostring(map_entry[1]) .. " with " .. tostring(map_entry[3]) .. " upvalues not found")
        return nil
      end
      if cached ~= nil and cached.how ~= how then
        host.note(menu_host.stem, "local " .. tostring(local_name) .. ": now the " .. how .. " copy (" .. tostring(map_entry[1]) .. " was redefined)")
      end
      cached = { closure = closure, upvalue_index = upvalue_index, top = top, under = under, how = how }
      found[local_name] = cached
      if how == "promoted" then
        host.note(menu_host.stem, "local " .. tostring(local_name) .. ": served from a patch's promoted copy (" .. tostring(map_entry[1]) .. "), not the retail one")
      end
    end
    return cached.closure, cached.upvalue_index, map_entry[4], debug_library
  end
  return setmetatable({}, {
    __index = function(_, local_name)
      local closure, upvalue_index, expected_type, debug_library = locate(local_name)
      if closure == nil then
        return nil
      end
      local _, value = debug_library.getupvalue(closure, upvalue_index)
      if expected_type ~= nil and value ~= nil and type(value) ~= expected_type then
        host.note(menu_host.stem, "local " .. tostring(local_name) .. " is a " .. type(value) .. ", not a " .. expected_type .. ": not served")
        return nil
      end
      return value
    end,
    __newindex = function(_, local_name, value)
      local closure, upvalue_index, _, debug_library = locate(local_name)
      if closure == nil then
        host.note(menu_host.stem, "no local " .. tostring(local_name) .. " (not in the host's map, or no VRFW.debug): not written")
        return
      end
      debug_library.setupvalue(closure, upvalue_index, value)
    end,
  })
end

local function host_of(stem)
  local menu_host = host.hosts[stem]
  if menu_host == nil then
    menu_host = { stem = stem, points = {}, lists = {}, map = {}, done = {}, listed = false, egen = -1, active = false }
    menu_host.L = make_locals(menu_host)
    host.hosts[stem] = menu_host
  end
  return menu_host
end

-- The game version a patch folder or a script name ends with.
local VERSION_SUFFIX = "_%d+%.%d+[%.%d]*$"

local function stem_here()
  local patch_file = VRFW.patch and VRFW.patch.file
  local dir = type(patch_file) == "string" and patch_file:match("([^/]+)/[^/]+$") or nil
  if dir == nil then
    return nil
  end
  return (dir:gsub(VERSION_SUFFIX, ""))
end

--- VRFW.host.stem(): the menu stem of the patch file being loaded (its folder), or nil outside a patch load. Safe at load.
function host.stem()
  return stem_here()
end

--- VRFW.host.script(): the game script the patch file being loaded runs in (the `script` of its lua_patch.toml record, without the game version), or nil outside a patch load. Safe at load.
function host.script()
  local script = VRFW.patch and VRFW.patch.script
  if type(script) ~= "string" then
    return nil
  end
  return (script:gsub(VERSION_SUFFIX, ""))
end

--- VRFW.host.in_coroutine(): true when the running code is a coroutine it may yield from, false on the VM's main thread (the game calls Step there). Lua 5.2's coroutine.running() answers the main thread too, never nil: test with this, not against nil. Safe at load.
function host.in_coroutine()
  local _, main = coroutine.running()
  return not main
end

--- VRFW.host.locals(stem): the retail script locals of menu `stem` (its host's `L`), nil when the menu has no host. Call: in a handler.
function host.locals(stem)
  local menu_host = host.hosts ~= nil and host.hosts[stem] or nil
  return menu_host ~= nil and menu_host.L or nil
end

--- VRFW.host.local_value(stem, name): the retail script local `name` of menu `stem` (host locals map), nil when the menu has no host or the local cannot be read (logged by the host). Call: in a handler.
function host.local_value(stem, name)
  local locals = host.locals(stem)
  if locals == nil then
    return nil
  end
  return locals[name]
end

--- VRFW.host.set_local(stem, name, value): writes the retail script local `name` of menu `stem`; false when the menu has no host (a local the map lacks is logged by the host and left alone). Call: in a handler.
function host.set_local(stem, name, value)
  local locals = host.locals(stem)
  if locals == nil then
    return false
  end
  locals[name] = value
  return true
end

--- VRFW.host.call_global(name, ...): calls the script's global function `name` with the arguments and answers its results; nil when there is no such function. Call: in a handler.
function host.call_global(name, ...)
  local f = rawget(_ENV, name)
  if type(f) == "function" then
    return f(...)
  end
  return nil
end

hook_point = function(menu_host, name, create)
  if not menu_host.active then
    return
  end
  local point_record = menu_host.points[name]
  if point_record == nil then
    point_record = { name = name }
    menu_host.points[name] = point_record
  end
  point_record.create = point_record.create or create or false
  install(menu_host, point_record)
end

-- Logs every hook handler a patch file of this script registered on its own stem when that stem has no host: no
-- dispatcher ever calls it (a host comes only from a [[host]] record of the game profile, docs/internal/lua-hosts.md).
-- A `hosted_only` handler (an every-menu patch's, on whatever script it runs in) is dropped there without a note: the
-- note was 1,600 lines a session for the trigger scripts and the unnamed VMs (owner log 2026-12-11). A VRFW.host.wrap
-- handler (`wraps_global`) runs without a host: host.settle puts it straight on the global.
local function note_unhosted()
  for stem, points_of_stem in pairs(host.reg) do
    local menu_host = host.hosts[stem]
    if not (menu_host ~= nil and menu_host.active) then
      for point, list in pairs(points_of_stem) do
        local kept = {}
        for _, entry in ipairs(list) do
          if not (entry.hosted_only and entry.script == stem) then
            kept[#kept + 1] = entry
            if CALLS[entry.phase] and entry.script == stem and not entry.wraps_global then
              host.note(stem, entry.id .. " (" .. point .. ", " .. entry.phase .. ") never runs: " .. stem
                .. " has no framework host (add its [[host]] record to the game profile's lua.toml)")
            end
          end
        end
        points_of_stem[point] = kept
      end
    end
  end
end

--- Internal: Marks the hosts settled and applies what was registered so far to the active ones.
function host.settle()
  host.run_queue()
  --- Internal: true once host.settle has run for the open menu.
  host.settled = true
  for _, menu_host in pairs(host.hosts) do
    if menu_host.active then
      for _, point_record in pairs(menu_host.points) do
        install(menu_host, point_record)
      end
    end
  end
  note_unhosted()
  local waiting = host.unhosted
  host.unhosted = {}
  table.sort(waiting, function(left, right) return left.seq < right.seq end)
  for _, waiting_wrap in ipairs(waiting) do
    local waiting_host = host.hosts[waiting_wrap.stem]
    if not (waiting_host ~= nil and waiting_host.active) then
      host.wrap_global(waiting_wrap)
    end
  end
  -- the OnInit installers of this patch run go on the OnInit every patch file left (registration order: the later one
  -- is the outer one), never on a copy a later file emitted again (route-board.md section 6)
  local installs = host.init_installs
  host.init_installs = nil
  if installs ~= nil and type(host.install_at_init) == "function" then
    for _, install_fn in ipairs(installs) do
      host.install_at_init(install_fn)
    end
  end
  -- the notes of the patch run wait for the engine's log command, which this script has only once it is up: a screen
  -- without a host has no dispatcher that would write them later, so its «never runs» notes stayed unseen
  if #host.notes > 0 and type(host.install_at_init) == "function" and type(get_global("OnInit")) == "function" then
    host.install_at_init(host.flush)
  end
  -- this script object's command functions are registered after its patch files ran: the command hooks go back on them
  -- at its OnInit, before every other OnInit code (the outermost wrapper; 085_command_hooks.lua)
  if type(host.rehook_commands) == "function" and type(get_global("OnInit")) == "function" then
    host.install_at_init(host.rehook_commands)
  end
end

-- Internal: VRFW.host.wrap(name, make [, spec]) -> true when `name` is a global function of this script.
host.unhosted = host.unhosted or {}
--- Internal: record of the globals already wrapped by the host.
host.wrapped = host.wrapped or {}
local wrap_seq = 0

local function wrap_site(level)
  local debug_library = DEBUG_LIBRARY or VRFW.debug
  local info = debug_library ~= nil and type(debug_library.getinfo) == "function" and debug_library.getinfo(level + 1, "Sl") or nil
  if info == nil or type(info.source) ~= "string" then
    return nil, nil
  end
  local source = info.source:gsub("^[=@]", ""):gsub("^patch:", "")
  return source, source .. ":" .. tostring(info.currentline)
end

local function wrap_target(name)
  local other = FRAME_ENTRY[name]
  if type(get_global(name)) ~= "function" and other ~= nil and type(get_global(other)) == "function" then
    return other
  end
  return name
end

--- Internal: Wraps the global of wrap_spec; answers true, or false, why when that global does not exist.
function host.wrap_global(wrap_spec)
  local target = wrap_target(wrap_spec.name)
  local cur = get_global(target)
  if type(cur) ~= "function" then
    host.note(wrap_spec.stem, wrap_spec.name .. " is not defined in this script: " .. wrap_spec.id .. " never runs")
    return false, wrap_spec.name .. " is not defined in this script"
  end
  if host.wrapped[wrap_spec.id] == cur then
    return true
  end
  local wrapper = host.record_wrapper(wrap_spec.make(cur), cur)
  host.wrapped[wrap_spec.id] = wrapper
  set_global(target, wrapper)
  return true
end

--- VRFW.host.wrap(name, make[, spec]): replaces global function `name` with make(previous). Returns true, or false and why. Safe at load.
function host.wrap(name, make, spec)
  if type(name) ~= "string" or type(make) ~= "function" then
    return refuse(name, "VRFW.host.wrap(name, make [, spec]): a string and a function expected")
  end
  spec = spec or {}
  if type(get_global(wrap_target(name))) ~= "function" then
    return false, name .. " is not defined in this script"
  end
  local source, site = wrap_site((tonumber(spec.level) or 1) + 1)
  local stem = spec.stem
  if stem == nil then
    local dir = type(source) == "string" and source:match("([^/]+)/[^/]+$") or nil
    stem = dir ~= nil and (dir:gsub(VERSION_SUFFIX, "")) or stem_here()
  end
  local mod = type(source) == "string" and source:match("^mods/([^/]+)/") or caller_mod() or "patch"
  local id = spec.id
  if id == nil then
    if site == nil then
      wrap_seq = wrap_seq + 1
      site = "call" .. wrap_seq
    end
    id = mod .. ".wrap_" .. site:gsub("[^%w]", "_") .. "_" .. name
  end
  local wrap_spec = { name = name, make = make, stem = stem, id = id }
  local list = stem ~= nil and host.reg[stem] and host.reg[stem][name] or nil
  local seq = nil
  for _, entry in ipairs(list or {}) do
    if entry.id == id and entry.phase == "around" then
      seq = entry.seq
    end
  end
  local menu_host = stem ~= nil and host.hosts[stem] or nil
  if seq ~= nil and menu_host ~= nil and menu_host.active then
    return true
  end
  -- A host that is up takes the wrap as one of its handlers: its dispatcher hooks the global again when the script
  -- redefines it, and a wrapper set straight on the global would be dropped there.
  if stem == nil or (DEBUG_LIBRARY or VRFW.debug) == nil or (host.settled and menu_host == nil) then
    return host.wrap_global(wrap_spec)
  end
  seq = seq or (host.seq + 1)
  local under, wrapper = nil, nil
  local entry = host.on(stem, name, { id = id, phase = "around", priority = 1000000 - seq, fn = function(next_handler, ...)
    if next_handler ~= under then
      under, wrapper = next_handler, make(next_handler)
    end
    return wrapper(...)
  end })
  if menu_host == nil then
    if entry then
      entry.wraps_global = true
    end
    wrap_spec.seq = seq
    host.unhosted[#host.unhosted + 1] = wrap_spec
  end
  return true
end

--- VRFW.host.with_function(name, make, fn, ...): runs fn(...) while global function `name` is make(previous), then puts the previous one back; answers fn's results, and raises fn's error again after the restore. Call: in a handler.
function host.with_function(name, make, fn, ...)
  local previous = get_global(name)
  if type(previous) ~= "function" then
    return fn(...)
  end
  set_global(name, host.record_wrapper(make(previous), previous))
  local results = table.pack(pcall(fn, ...))
  set_global(name, previous)
  if not results[1] then
    error(results[2], 0)
  end
  return table.unpack(results, 2, results.n)
end

--- VRFW.host.with_global(name, value, fn, ...): runs fn(...) while global `name` holds value, then puts the previous value back; answers fn's results, and raises fn's error again after the restore. Call: in a handler.
function host.with_global(name, value, fn, ...)
  local previous = get_global(name)
  set_global(name, value)
  local results = table.pack(pcall(fn, ...))
  set_global(name, previous)
  if not results[1] then
    error(results[2], 0)
  end
  return table.unpack(results, 2, results.n)
end

--- VRFW.host.call_with_arg(fn, index, value, ...): calls fn(...) with argument `index` set to value and every other argument as given, never adding trailing nils (a wrapper of funcLuaCommand / funcLuaMenuCommand replaces an argument through it: the cross-menu call counts nils it does not pass on, docs/framework/menu-event.md); answers fn's results. Safe at load.
function host.call_with_arg(fn, index, value, ...)
  local args = table.pack(...)
  args[index] = value
  return fn(table.unpack(args, 1, math.max(args.n, index)))
end

--- Internal: the dotted paths made callable by their whole name (host.callback_name).
host.callback_names = host.callback_names or {}
--- VRFW.host.callback_name(path): the engine and the retail MENU_DEF windows call a callback by its whole name (`OpenSubWindow`'s done callback, `SetSubWindowCallback_MoveSubIndex`, `SetSubwindowCallback_UpdateListItem`, a cross call), as one key of the script's globals; this makes the dotted path (`Mod.member.fn`) such a key, calling the function the path names at call time; answers the path. Safe at load.
function host.callback_name(path)
  if not path:find(".", 1, true) or host.callback_names[path] ~= nil then
    return path
  end
  local forward = function(...)
    local fn = get_global(path)
    if type(fn) ~= "function" then
      error("VRFW.host.callback_name: " .. path .. " is not a function", 2)
    end
    return fn(...)
  end
  host.callback_names[path] = forward
  rawset(_ENV, path, forward)
  return path
end

--- Internal: record of the globals wrapped through host.wrap_once.
host.wrapped_once = host.wrapped_once or {}
-- The periodic tasks of this script (VRFW.host.every): one Step wrapper runs them all, each every `steps` frames,
-- instead of one Step wrapper and one counter per task (audit 2026-11-29 P8: 7-10 such wrappers in every menu).
local every_tasks = nil

-- the step's results, once the due tasks ran (no table per frame); a task of VRFW.host.once leaves after its run
local function run_every(...)
  local tasks = every_tasks
  local kept, due = 0, #tasks
  for i = 1, due do
    local task = tasks[i]
    task.left = task.left - 1
    local ran = task.left <= 0
    if ran then
      task.left = task.steps
      local ok, err = pcall(task.fn)
      if not ok and not task.failed then
        task.failed = true
        host.note(task.owner, "periodic task failed: " .. tostring(err))
      end
    end
    if not (ran and task.once) then
      kept = kept + 1
      tasks[kept] = task
    end
  end
  -- tasks a task added while they ran move down behind the kept ones
  local total = #tasks
  for i = due + 1, total do
    kept = kept + 1
    tasks[kept] = tasks[i]
  end
  for i = total, kept + 1, -1 do
    tasks[i] = nil
  end
  return ...
end

-- Adds `task` to this script's frame tasks (one Step wrapper runs them all); the same owner replaces its task.
local function add_every_task(task)
  if every_tasks == nil then
    every_tasks = {}
    local ok, why = host.wrap("Step", function(game_step)
      return function(...)
        return run_every(game_step(...))
      end
    end, { id = "VRFW.host.every" })
    if not ok then
      every_tasks = nil
      return false, why
    end
  end
  for i, existing in ipairs(every_tasks) do
    if existing.owner == task.owner then
      every_tasks[i] = task
      return true
    end
  end
  every_tasks[#every_tasks + 1] = task
  return true
end

--- VRFW.host.every(owner, steps, fn[, first]): runs fn() once every `steps` frames of this script (after its Step, or PostStep when it has no Step); `first` = true also runs it at the first frame. The same owner replaces its task. Returns true, or false and why when this script has no frame step. Safe at load.
function host.every(owner, steps, fn, first)
  if type(owner) ~= "string" or type(fn) ~= "function" then
    return refuse(owner, "VRFW.host.every(owner, steps, fn): a string and a function expected")
  end
  steps = math.max(1, math.floor(tonumber(steps) or 1))
  return add_every_task({ owner = owner, steps = steps, fn = fn, left = first == true and 1 or steps })
end

--- VRFW.host.once(owner, fn): runs fn() once, at this script's next frame (after its Step, or PostStep when it has no Step), then forgets it: the place for a first look that needs a callback (a subscription, a command). The same owner replaces its task. Returns true, or false and why when this script has no frame step. Safe at load.
function host.once(owner, fn)
  if type(owner) ~= "string" or type(fn) ~= "function" then
    return refuse(owner, "VRFW.host.once(owner, fn): a string and a function expected")
  end
  return add_every_task({ owner = owner, steps = 1, fn = fn, left = 1, once = true })
end

--- VRFW.host.wrap_once(name, owner, fn[, opts]): wraps global `name` once per owner; fn gets the previous function and the arguments; opts.create wraps a function that does nothing when the script has none. Safe at load.
function host.wrap_once(name, owner, fn, opts)
  local current = _ENV[name]
  if current == nil and type(opts) == "table" and opts.create == true then
    current = function() end
  end
  if type(current) ~= "function" then
    return false, name .. " is not defined in this script"
  end
  local key = tostring(owner) .. "|" .. name
  local reg = host.wrapped_once[key]
  if reg == nil then
    reg = { top = nil, passing = nil }
    host.wrapped_once[key] = reg
  end
  if reg.top == current then
    return true
  end
  local prev = current
  local wrapper

  -- Restores the passing mark and hands the call's results on as they are (no table: it runs every frame).
  local function finish(before, ok, ...)
    reg.passing = before
    if not ok then
      error((...), 0)
    end
    return ...
  end

  local function call_prev(mark, ...)
    local before = reg.passing
    reg.passing = mark
    return finish(before, pcall(prev, ...))
  end

  local function nxt(...)
    return call_prev(wrapper, ...)
  end

  wrapper = function(...)
    if reg.passing ~= nil and reg.passing ~= wrapper then
      return call_prev(nil, ...)
    end
    return fn(nxt, ...)
  end
  reg.top = host.record_wrapper(wrapper, prev)
  _ENV[name] = wrapper
  return true
end

--- Internal: Takes a kept argument list from `free` (or a new one) and fills it with the arguments.
local function args_take(free, ...)
  local list = table.remove(free) or {}
  local count = select("#", ...)
  for i = 1, count do
    list[i] = (select(i, ...))
  end
  list.n = count
  return list
end

--- Internal: Empties an argument list and keeps it in `free` for the next call.
local function args_give(free, list)
  for i = 1, list.n do
    list[i] = nil
  end
  free[#free + 1] = list
end

--- VRFW.host.wrap_parts(name, owner, parts): wraps global `name` once per owner; `parts.before(...)` and `parts.after(...)` run in a pcall with the call's arguments, `parts.around(previous, ...)` makes the call, `parts.on_error(err, phase)` takes their errors (default: one note); the results pass through. Makes no garbage per call (argument lists are kept and reused), so it fits Step and PostStep. Returns what wrap_once returns. Safe at load.
function host.wrap_parts(name, owner, parts)
  local free = {}
  local function failed(phase, err)
    if parts.on_error ~= nil then
      parts.on_error(err, phase)
    else
      host.note(owner, name .. " " .. phase .. " error: " .. tostring(err))
    end
  end
  local function finish(args, ...)
    local ok, err = pcall(parts.after, table.unpack(args, 1, args.n))
    args_give(free, args)
    if not ok then
      failed("after", err)
    end
    return ...
  end
  return host.wrap_once(name, owner, function(previous, ...)
    if parts.before ~= nil then
      local ok, err = pcall(parts.before, ...)
      if not ok then
        failed("before", err)
      end
    end
    if parts.after == nil then
      if parts.around ~= nil then
        return parts.around(previous, ...)
      end
      return previous(...)
    end
    local args = args_take(free, ...)
    if parts.around ~= nil then
      return finish(args, parts.around(previous, ...))
    end
    return finish(args, previous(...))
  end)
end

--- Internal: Declares a named list of a host, with its default.
function host.list(stem, name, def)
  host_of(stem).lists[name] = def or {}
end

--- Advanced: Declares a menu host (stem, locals, points); answers the host, or false, why.
function host.host(stem, spec)
  if type(stem) == "table" and spec == nil then
    stem, spec = nil, stem
  end
  stem = stem or stem_here()
  if type(stem) ~= "string" then
    return refuse("host", "VRFW.host.host: no stem (call it from a patch file of the script's folder, or pass the stem)")
  end
  spec = spec or {}
  local menu_host = host_of(stem)
  for k, v in pairs(spec.locals or {}) do
    menu_host.map[k] = v
  end
  for k, v in pairs(spec.lists or {}) do
    menu_host.lists[k] = v
  end
  menu_host.active = true
  local want = {}
  for point, list in pairs(host.reg[stem] or {}) do
    for _, entry in ipairs(list) do
      if CALLS[entry.phase] then
        want[point] = want[point] or entry.create
      end
    end
  end
  for _, name in ipairs(spec.functions or {}) do
    if want[name] == nil then
      want[name] = false
    end
  end
  for name, create in pairs(want) do
    hook_point(menu_host, name, create)
  end
  return menu_host
end

--- Internal: The retail function saved under `name`, or nil.
function host.retail_function(name)
  return host.retail[name]
end

--- Internal: A function that calls the version of `name` underneath this stem's handlers.
function host.original(stem, name)
  return function(...)
    local menu_host = host.hosts[stem]
    local point_record = menu_host and menu_host.points[name]
    local under
    if point_record ~= nil and point_record.dispatch ~= nil then
      under = point_record.prev
    else
      under = get_global(name)
    end
    if under ~= nil then
      return under(...)
    end
  end
end

--- Internal: A text report of a host's points and handlers.
function host.report(stem)
  local lines = {}
  local menu_host = host.hosts[stem]
  local points = {}
  for point in pairs(host.reg[stem] or {}) do
    points[#points + 1] = point
  end
  table.sort(points)
  for _, point in ipairs(points) do
    local parts = {}
    for _, phase in ipairs({ "before", "around", "after", "edit", "item" }) do
      local ids = {}
      for _, entry in ipairs(host.order(stem, point, phase)) do
        ids[#ids + 1] = entry.id
      end
      if #ids > 0 then
        parts[#parts + 1] = phase .. " " .. table.concat(ids, ", ")
      end
    end
    local hooked = menu_host and (menu_host.points[point] ~= nil and (menu_host.points[point].dispatch ~= nil and "hooked" or "not defined")
      or (menu_host.lists[point] ~= nil and "list") or (point == "@edit" and "edit")) or "no host"
    lines[#lines + 1] = stem .. ":" .. point .. " [" .. hooked .. "] " .. table.concat(parts, "; ")
  end
  return table.concat(lines, "\n")
end

--- Internal: Runs the host work queued in VRFW.host_queue (before the host existed, or by a library that only defines at load), then clears the queue. host.settle calls it.
function host.run_queue()
  if type(VRFW.host_queue) ~= "table" then
    return
  end
  local queue = VRFW.host_queue
  --- Advanced: Queue of host work that runs when the host settles ({"on", stem, point, spec}, {"add", ...}, {"wrap", name, make, spec}, {"call", fn}); cleared once it ran.
  VRFW.host_queue = nil
  for _, queued in ipairs(queue) do
    if queued[1] == "on" then
      host.on(queued[2], queued[3], queued[4])
    elseif queued[1] == "add" then
      host.add(queued[2], queued[3], queued[4])
    elseif queued[1] == "wrap" then
      local wrap_spec = queued[4] or {}
      host.wrap_global({ name = queued[2], make = queued[3], stem = stem_here(), id = wrap_spec.id or ("queued.wrap_" .. queued[2]) })
    elseif queued[1] == "call" then
      -- Work a library defers from its load to the settle: it runs once here, before any engine callback.
      local ok, err = pcall(queued[2])
      if not ok then
        host.note(stem_here() or "host", "a queued call failed: " .. tostring(err))
      end
    end
  end
end
