-- lua_patch.scope: every (the host command hooks every patch file calls)

-- VRFW.host command hooks: the one wrapper of this VM's funcLuaCommand / funcLuaMenuCommand.
VRFW.host = VRFW.host or {}
if VRFW.host.hook_command == nil then
  local H = VRFW.host
  local LOG = VRFW.commands.VRFW_LOG
  local PRIORITY_TEMPORARY = -1000000000
  --- Priority value that puts a command hook closest to the game's own command. Safe at load.
  H.INNERMOST = 1000000000
  --- Priority value that puts a hook or command hook outside the mods' default ones (priority 0): it runs first and
  --- wraps them. Safe at load.
  H.OUTER = -1000
  local pack, unpack = table.pack, table.unpack

  local SLOTS = {}                   -- function name -> slot
  local seq = 0
  local with_depth = 0

  -- kind: nil / false = funcLuaCommand, "post" = funcLuaMenuPostCommand, any other true value = funcLuaMenuCommand
  local function slot_of(kind)
    local name = (kind == "post" and "funcLuaMenuPostCommand") or (kind and "funcLuaMenuCommand") or "funcLuaCommand"
    local s = SLOTS[name]
    if s == nil then
      s = { name = name, by_id = {}, any = {}, gen = 0, chains = {}, chains_gen = -1, passing = nil, top = nil,
        base = nil, pending = {}, watch = {} }
      SLOTS[name] = s
    end
    return s
  end

  local function log(...)
    local f = _ENV.funcLuaCommand
    if type(f) == "function" then
      pcall(f, LOG, "command_hooks", ...)
    end
  end

  local trace_on = nil
  local function trace(...)
    if trace_on == nil then
      local f = _ENV.funcLuaCommand
      if type(f) ~= "function" then
        return
      end
      local ok, on = pcall(f, VRFW.commands.VRFW_DEBUG_SWITCH, "command_hooks")
      trace_on = ok and (on == true or on == 1)
    end
    if trace_on then
      log(...)
    end
  end

  local function crc_text(c)
    if type(c) ~= "number" then
      return tostring(c)
    end
    c = math.floor(c) % 4294967296
    return string.format("0x%04X%04X", math.floor(c / 65536), c % 65536)
  end

  -- The caller census (debug switch command_callers, docs/framework/debug-flags.md): every command this VM's dispatcher
  -- passes is counted; one call in `sample` is traced to its calling file line (and the line that called that file)
  -- and counted `sample` times. Each CENSUS_BATCH calls the VM hands its counts to the loader (CMND_VRFW_COMMAND_CENSUS),
  -- which writes one `command census:` line for every VM together per `every_s` seconds ([config.debug]
  -- command_callers_every_s / _top / _sample): a line per batch was 83 % of the 2026-11-29 log, and a full trace per
  -- call was the census's own cost.
  local CENSUS_SWITCH, CENSUS_BATCH, CENSUS_DEPTH = "command_callers", 2000, 10
  local CENSUS_SETTINGS = { "every_s", "top", "sample" }   -- [config.debug] command_callers_<name>, read once per VM
  -- The frame budget: a menu whose commands per frame stay above [config.debug] command_callers_frame_budget over
  -- BUDGET_WINDOWS windows in a row of at least BUDGET_FRAMES frames each logs one line in the session with its most
  -- traced callers (a per-frame call loop came back). A window counts frames, not batches: until 2026-11-29 a batch of
  -- 2000 calls was the window, so the burst of a menu's opening (soccer_vs_cpu_list_menu: ~6000 commands in its first
  -- 3 frames, loader_fps.log 18:53:44) read as "2000 commands a frame".
  local BUDGET_WINDOWS, BUDGET_FRAMES, BUDGET_CALLERS = 3, 120, 3
  -- A burst: one frame of this menu with at least BURST_CALLS commands logs one line per menu and top caller with that
  -- frame's most traced callers. The FRAME lines name a slow frame's commands but not their callers (2026-11-29
  -- 18:52-18:53: four slow frames in «menus» of ~2,845 commands each, 0x99871CC5 452, 0x214DA123 212), and the
  -- 60-second census lines drown such a frame in the per-frame callers.
  local BURST_CALLS = 500
  local census = nil                 -- nil = switch not read yet, false = off, else { n, tick, by, every_s, top, sample,
                                     -- frame_budget, frames, over }
  local census_debug = nil           -- the debug library the census reads callers with

  -- The engine's debug library of this VM: the global one (mod script VMs), else the one lua_patch gives every patched
  -- menu VM as VRFW.debug ([lua_patch] debug_lib); nil when neither has getinfo.
  -- (Two plain reads: a list of the two stops at its first nil, so `ipairs` never reached VRFW.debug in a menu VM,
  -- which has no global debug, and the census was off in every menu until 2026-11-28.)
  local function debug_library()
    local global = rawget(_ENV, "debug")
    if type(global) == "table" and type(global.getinfo) == "function" then
      return global
    end
    local given = type(VRFW) == "table" and rawget(VRFW, "debug") or nil
    if type(given) == "table" and type(given.getinfo) == "function" then
      return given
    end
    return nil
  end

  -- The census of this VM with its [config.debug] settings (each a whole number of at least 1).
  local function census_new(f)
    local c = { n = 0, tick = 1, by = {} }
    for _, name in ipairs(CENSUS_SETTINGS) do
      local ok, v = pcall(f, VRFW.commands.VRFW_CONFIG_GET, "VRFW", "debug.command_callers_" .. name)
      c[name] = (ok and type(v) == "number" and v >= 1) and math.floor(v) or 1
    end
    local ok, budget = pcall(f, VRFW.commands.VRFW_CONFIG_GET, "VRFW", "debug.command_callers_frame_budget")
    c.frame_budget = (ok and type(budget) == "number" and budget >= 1) and budget or nil   -- nil = no budget
    c.frames, c.over, c.win_calls, c.win_by = 0, 0, 0, {}
    c.frame_calls, c.frame_by = 0, {}
    return c
  end

  local function census_on()
    if census == nil then
      local f = _ENV.funcLuaCommand
      if type(f) ~= "function" then
        return false
      end
      census = false                 -- The reads below pass this dispatcher too: they must see the census off.
      local ok, on = pcall(f, VRFW.commands.VRFW_DEBUG_SWITCH, CENSUS_SWITCH)
      local switched = ok and (on == true or on == 1)
      census_debug = switched and debug_library() or nil
      census = census_debug ~= nil and census_new(f) or false
      if switched and not census then
        -- every VM without the debug library answers the same: one line in the session (CMND_VRFW_LOG_ONCE)
        pcall(f, VRFW.commands.VRFW_LOG_ONCE, "command_hooks census off", "command_hooks",
          "census off: the switch is on but this VM has neither debug.getinfo nor VRFW.debug (one line in the session)")
      end
    end
    return census ~= false
  end

  -- The first Lua line under the command hooks that made this call: a patch file's chunk name or the game script's,
  -- then the line of another file that called it ("003_param.lua:23 < 010_top_bar.lua:746"), so a library names its user.
  local function census_caller()
    local first, first_source = nil, nil
    for level = 3, CENSUS_DEPTH do
      local info = census_debug.getinfo(level, "Sl")
      if info == nil then
        break
      end
      local source = tostring(info.short_src)
      if info.what ~= "C" and not source:find("085_command_hooks", 1, true) then
        local line = source .. ":" .. tostring(info.currentline)
        if first == nil then
          first, first_source = line, source
        elseif source ~= first_source then
          return first .. " < " .. line
        end
      end
    end
    return first or "?"
  end

  local census_window_callers

  -- The frame that just ended, when it was a burst (BURST_CALLS commands or more): one line per menu and top caller.
  local function census_burst()
    local calls, by = census.frame_calls, census.frame_by
    census.frame_calls, census.frame_by = 0, {}
    if calls < BURST_CALLS or census.frame_budget == nil then
      return
    end
    local f = _ENV.funcLuaCommand
    if type(f) ~= "function" then
      return
    end
    local top, most = "?", 0
    for key, n in pairs(by) do
      if n > most then top, most = key, n end
    end
    local menu = tostring(H.script and H.script() or "?")
    pcall(f, VRFW.commands.VRFW_LOG_ONCE, "command census burst " .. menu .. " " .. top, "command_hooks",
      string.format("%s: a burst of %d commands in one frame (%d+, a slow frame's commands); most traced: %s",
        menu, calls, BURST_CALLS, census_window_callers(by)))
  end

  local census_flush

  -- One frame entry of this menu ran (the census's own Step handler, installed at OnInit below). A frame of this menu
  -- above the frame budget hands its batch over now, so the loader adds its traced callers to the running frame and a
  -- slow frame's FRAME line names them, also when its commands are spread over several menus none of which reaches a
  -- burst (owner log 2026-12-01: the Player Bank's first open, 8.8 k commands, named no caller).
  local function census_frame()
    if census then
      census.frames = census.frames + 1
      local heavy = census.frame_budget ~= nil and census.frame_calls > census.frame_budget
      census_burst()
      if heavy and census.n > 0 then
        census_flush()
      end
    end
  end

  -- The most traced callers of the window, "key xN; ..." (at most BUDGET_CALLERS).
  census_window_callers = function(by)
    local list = {}
    for key, n in pairs(by) do
      list[#list + 1] = { key = key, n = n }
    end
    table.sort(list, function(a, b) return a.n > b.n end)
    local shown = {}
    for i = 1, math.min(#list, BUDGET_CALLERS) do
      shown[i] = list[i].key .. " x" .. list[i].n
    end
    return table.concat(shown, "; ")
  end

  -- The frame budget check, fed with each batch of `total` calls and its traced callers `by`: once the window has
  -- BUDGET_FRAMES frames its commands per frame are weighed; one line in the session per menu once the windows stay over.
  local function census_budget(f, total, by)
    local budget = census.frame_budget
    if budget == nil or census.over < 0 then
      return
    end
    census.win_calls = census.win_calls + total
    for key, n in pairs(by) do
      census.win_by[key] = (census.win_by[key] or 0) + n
    end
    local frames = census.frames
    if frames < BUDGET_FRAMES then
      return
    end
    local per_frame, callers = census.win_calls / frames, census.win_by
    census.frames, census.win_calls, census.win_by = 0, 0, {}
    census.over = per_frame > budget and census.over + 1 or 0
    if census.over >= BUDGET_WINDOWS then
      census.over = -1               -- told once for this VM; CMND_VRFW_LOG_ONCE keeps it once in the session
      local menu = tostring(H.script and H.script() or "?")
      pcall(f, VRFW.commands.VRFW_LOG_ONCE, "command census frame budget " .. menu, "command_hooks",
        string.format("%s: %.0f commands a frame over %d windows of %d+ frames in a row, above the frame budget %s "
          .. "(debug.command_callers_frame_budget): a per-frame call loop; most traced: %s",
          menu, per_frame, BUDGET_WINDOWS, BUDGET_FRAMES, tostring(budget), census_window_callers(callers)))
    end
  end

  -- Hands this VM's counts to the loader and starts a new batch.
  census_flush = function()
    local rows = {}
    for key, calls in pairs(census.by) do
      rows[#rows + 1] = key .. "\t" .. calls
    end
    local total, by = census.n, census.by
    census.n, census.by = 0, {}
    local f = _ENV.funcLuaCommand
    if type(f) == "function" then
      census_budget(f, total, by)
      pcall(f, VRFW.commands.VRFW_COMMAND_CENSUS, total, table.concat(rows, "\n"), census.every_s, census.top,
        census.sample)
    end
  end

  -- The gap to the next traced call: 1 .. 2 * sample - 1, `sample` on average (a small LCG of its own, so the game's
  -- math.random sequence is left alone). A fixed gap of `sample` lined up with the menus' per-frame command sequence:
  -- the same few callers were traced every time, each with the same count (the 2026-11-29 15:36 census gave nine
  -- player plate callers counts 64 apart), so the census named the wrong lines.
  local census_seed = 12345
  local function census_gap(sample)
    if sample <= 1 then
      return 1
    end
    census_seed = (census_seed * 1103515245 + 12345) % 2147483648
    return 1 + math.floor(census_seed / 65536) % (2 * sample - 1)
  end

  local function census_count(c)
    census.n = census.n + 1
    census.frame_calls = census.frame_calls + 1
    census.tick = census.tick - 1
    if census.tick <= 0 then
      census.tick = census_gap(census.sample)
      local key = crc_text(c) .. " " .. census_caller()
      local by, fby = census.by, census.frame_by
      by[key] = (by[key] or 0) + census.sample
      fby[key] = (fby[key] or 0) + census.sample
    end
    if census.n >= CENSUS_BATCH then
      census_flush()
    end
  end

  local function flush_pending(s)
    if type(_ENV.funcLuaCommand) ~= "function" then
      return
    end
    local lines = s.pending
    s.pending = {}
    for _, line in ipairs(lines) do
      trace(line.owner, "hooks", s.name, line.ids)
    end
  end

  -- the handlers of command c, outermost first (cached per registry generation)
  local function chain_of(s, c)
    if s.chains_gen ~= s.gen then
      s.chains, s.chains_gen = {}, s.gen
    end
    local list = s.chains[c]
    if list ~= nil then
      return list
    end
    list = {}
    for _, h in ipairs(s.by_id[c] or {}) do
      list[#list + 1] = h
    end
    for _, h in ipairs(s.any) do
      list[#list + 1] = h
    end
    table.sort(list, function(a, b)
      if a.priority ~= b.priority then
        return a.priority < b.priority
      end
      return a.seq < b.seq
    end)
    s.chains[c] = list
    return list
  end

  local last_nil_caller = nil
  local function note_nil_command(s)
    local where = "?"
    if debug and debug.traceback then
      local ok, tb = pcall(debug.traceback, "", 3)
      if ok and type(tb) == "string" then
        local frames = {}
        for line in tb:gmatch("[^\n]+") do
          line = line:gsub("^%s+", "")
          if line ~= "" and line ~= "stack traceback:" then
            frames[#frames + 1] = line
            if #frames == 3 then
              break
            end
          end
        end
        where = table.concat(frames, " <- ")
      end
    end
    if where ~= last_nil_caller then
      last_nil_caller = where
      log(s.name, "called with a nil command id from", where)
    end
  end

  -- handler k of the chain, then the command function under the dispatcher
  local function run(s, list, k, real, ...)
    local h = list[k]
    if h == nil then
      local before = s.passing
      s.passing = (...)
      local r = pack(pcall(real, ...))
      s.passing = before
      if not r[1] then
        error(r[2], 0)
      end
      return unpack(r, 2, r.n)
    end
    local called, results = false, nil
    local function nxt(...)
      called = true
      results = pack(run(s, list, k + 1, real, ...))
      return unpack(results, 1, results.n)
    end
    local r = pack(pcall(h.fn, nxt, ...))
    if r[1] then
      return unpack(r, 2, r.n)
    end
    if called and results == nil then
      error(r[2], 0)                 -- The command under the handler failed: its error goes on.
    end
    if not h.failed then
      h.failed = true
      log("handler of", h.owner, "failed on", crc_text((...)), tostring(r[2]))
    end
    if called then
      return unpack(results, 1, results.n)
    end
    return run(s, list, k + 1, real, ...)
  end

  -- command c through the census and the handlers of its chain
  local function pass(s, real, c, ...)
    if census ~= false and census_on() then
      census_count(c)
    end
    local list = chain_of(s, c)
    if #list == 0 then
      return real(...)
    end
    return run(s, list, 1, real, ...)
  end

  -- the results of a watched command, once its observer was told it ran
  local function watched(watch, c, layer, ...)
    watch(c, layer)
    return ...
  end

  local function install(s)
    local current = _ENV[s.name]
    if type(current) ~= "function" then
      return false
    end
    if current == s.top then
      return true
    end
    local real = current
    if s.base == nil then
      s.base = real
    end
    local dispatch
    dispatch = function(...)
      local c = ...
      if s.pending[1] ~= nil then
        flush_pending(s)
      end
      if c == nil then
        note_nil_command(s)
        return real(...)
      end
      if s.passing ~= nil and s.passing == c then
        return real(...)             -- a dispatcher above already ran the handlers of this call
      end
      local watch = s.watch[c]
      if watch ~= nil then
        -- An observer of this command (the layer state cache): told before the call and again after it, since a
        -- handler of the chain may read the state in between. No table, no closure.
        local _, layer = ...
        watch(c, layer)
        return watched(watch, c, layer, pass(s, real, c, ...))
      end
      return pass(s, real, c, ...)
    end
    s.top = dispatch
    _ENV[s.name] = VRFW.host.record_wrapper(dispatch, real)
    return true
  end

  local function ids_of(id)
    if type(id) == "table" then
      return id
    end
    return { id }
  end

  local function add(s, id, fn, owner, priority)
    seq = seq + 1
    local h = { fn = fn, owner = owner, priority = priority, seq = seq }
    local list
    if id == "*" then
      list = s.any
    else
      list = s.by_id[id]
      if list == nil then
        list = {}
        s.by_id[id] = list
      end
    end
    for i = #list, 1, -1 do
      if list[i].owner == owner then
        table.remove(list, i)
      end
    end
    list[#list + 1] = h
    s.gen = s.gen + 1
  end

  local function remove(s, owner)
    local function drop(list)
      for i = #list, 1, -1 do
        if list[i].owner == owner then
          table.remove(list, i)
        end
      end
    end
    for _, list in pairs(s.by_id) do
      drop(list)
    end
    drop(s.any)
    s.gen = s.gen + 1
  end

  local globals_watched = false
  local function watch_registration()
    if globals_watched then
      return true
    end
    local ok_meta, meta = pcall(getmetatable, _ENV)
    if not ok_meta or (meta ~= nil and type(meta) ~= "table") then
      return false
    end
    if meta == nil then
      meta = {}
      if not pcall(setmetatable, _ENV, meta) then
        return false
      end
    end
    local previous = meta.__newindex
    meta.__newindex = function(globals, key, value)
      if previous == nil then
        rawset(globals, key, value)
      elseif type(previous) == "function" then
        previous(globals, key, value)
      else
        previous[key] = value
      end
      local s = SLOTS[key]
      if s ~= nil and type(rawget(globals, key)) == "function" then
        install(s)
      end
    end
    globals_watched = true
    return true
  end

  local LOGGED = {}

  --- VRFW.host.hook_command(id, fn, owner[, opts]): runs fn when the menu calls command `id`; return VRFW.host.HALT to stop the call. Safe at load.
  function H.hook_command(id, fn, owner, opts)
    opts = opts or {}
    if type(fn) ~= "function" or type(owner) ~= "string" or owner == "" then
      log("HookCommand: a handler function and an owner text are required", tostring(owner))
      return false, "a handler function and an owner text are required"
    end
    local s = slot_of(opts.post and "post" or opts.menu)
    for _, c in ipairs(ids_of(id)) do
      add(s, c, fn, owner, tonumber(opts.priority) or 0)
    end
    local ok = install(s)
    if not ok then
      watch_registration()
    end
    local key = s.name .. "|" .. owner
    if not LOGGED[key] then
      LOGGED[key] = true
      local list = {}
      for _, c in ipairs(ids_of(id)) do
        list[#list + 1] = crc_text(c)
      end
      if ok then
        trace(owner, "hooks", s.name, table.concat(list, " "))
      else
        s.pending[#s.pending + 1] = { owner = owner, ids = table.concat(list, " ") }
      end
    end
    return ok
  end

  local NO_HANDLERS = {}
  local function real_call(s, ...)
    local base = s.base
    if base == nil then
      base = _ENV[s.name]
    end
    return run(s, NO_HANDLERS, 1, base, ...)
  end

  --- Advanced: Calls funcLuaCommand underneath every hook.
  function H.real_command(...)
    return real_call(slot_of(false), ...)
  end

  --- Advanced: Calls funcLuaMenuCommand underneath every hook.
  function H.real_menu_command(...)
    return real_call(slot_of(true), ...)
  end

  --- VRFW.host.unhook_command(owner[, opts]): removes the command hooks of owner. Safe at load.
  function H.unhook_command(owner, opts)
    remove(slot_of(opts and (opts.post and "post" or opts.menu)), owner)
  end

  local function answer_of(v)
    if type(v) == "function" then
      return v
    end
    return function()
      return v
    end
  end

  --- Advanced: Runs fn(...) with command overrides; answers fn's results.
  function H.with_commands(overrides, fn, ...)
    with_depth = with_depth + 1
    seq = seq + 1
    local owner = "with_commands#" .. seq
    local priority = PRIORITY_TEMPORARY - with_depth
    local used = {}
    for c, v in pairs(overrides or {}) do
      if c ~= "menu" and c ~= "post" then
        local s = slot_of(false)
        add(s, c, answer_of(v), owner, priority)
        used[s] = true
      end
    end
    for _, kind in ipairs({ "menu", "post" }) do
      if type(overrides) == "table" and type(overrides[kind]) == "table" then
        for c, v in pairs(overrides[kind]) do
          local s = slot_of(kind == "post" and "post" or true)
          add(s, c, answer_of(v), owner, priority)
          used[s] = true
        end
      end
    end
    for s in pairs(used) do
      if not install(s) then
        log("WithCommands:", s.name, "does not exist yet: run without the answers")
      end
    end
    local r = pack(pcall(fn, ...))
    for s in pairs(used) do
      remove(s, owner)
    end
    with_depth = with_depth - 1
    if not r[1] then
      error(r[2], 0)
    end
    return unpack(r, 2, r.n)
  end

  -- A pcall's results without its status, or nil when the call failed: no table per call (the menus call the two
  -- helpers below about 100 k times a second, and a table per call kept the game's Lua collector busy, owner log
  -- 2026-11-29 14:04: sweep, malloc and free were a third of the slow frames' samples).
  local function results_of(ok, ...)
    if not ok then
      return nil
    end
    return ...
  end

  --- VRFW.host.command(id, ...): calls funcLuaCommand safely. Returns its results, or nil when it failed. Call only from OnInit, Step or another callback.
  function H.command(id, ...)
    return results_of(pcall(_ENV.funcLuaCommand, id, ...))
  end

  --- VRFW.host.text(id): the text of text row `id` (its name) in the player's language; "" when the row is missing. Call only from OnInit, Step or another callback.
  function H.text(id)
    local t = H.command(VRFW.commands.TEXT_GET, VRFW.crc32(id))
    return type(t) == "string" and t or ""
  end

  --- VRFW.host.try_command(id, ...): calls funcLuaCommand safely for a caller that must know whether the call ran. Returns true and its results, or false and the error. Call only from OnInit, Step or another callback.
  function H.try_command(id, ...)
    return pcall(_ENV.funcLuaCommand, id, ...)
  end

  --- VRFW.host.try_menu_command(id, ...): calls funcLuaMenuCommand safely for a caller that must know whether the call ran. Returns true and its results, or false and the error. Call only from OnInit, Step or another callback.
  function H.try_menu_command(id, ...)
    return pcall(_ENV.funcLuaMenuCommand, id, ...)
  end

  --- VRFW.host.menu_command(id, ...): calls funcLuaMenuCommand safely. Returns its results, or nil when it failed. Call only from OnInit, Step or another callback.
  function H.menu_command(id, ...)
    return results_of(pcall(_ENV.funcLuaMenuCommand, id, ...))
  end

  -- VRFW.host.layers: the open / shown / instance-count answers of this menu's layers, asked once and kept until
  -- something can change them (owner rule 2026-11-29: no menu asks the game the same thing every frame). Every show,
  -- hide, open, close or animation a script of this VM starts goes through funcLuaMenuCommand, whose dispatcher tells
  -- this cache (watch) and drops every answer (a parent's change can change its children's answers); the engine's own
  -- changes come with the layer callbacks (OnSetupLayer / OnOpenLayer / OnOpenEndLayer / OnCloseLayer /
  -- OnCloseEndLayer / OnUpdateLayer / OnChangeLayerGroup), another menu opening or closing with the menu event
  -- VRFW.menus_changed (VRFW.menu.presence). After a layer command through funcLuaMenuPostCommand (run later in the
  -- frame) the answers are dropped once more at the next frame entry. A change none of these see (a layer another VM
  -- shows) needs VRFW.host.layers.forget(). The polls it replaced asked the same three commands up to ~100 k times a
  -- second on the player plate (audit 2026-11-29 P1/P2); the per-frame drop it had first asked them again ~1.3 k times
  -- a second (owner log 2026-11-29 16:39).
  -- A show or hide (SET_LAYER_VISIBLE 0xCEBCA0, LAYER_VISIBLE_ALL 0xCEBA60) drops only the shown answers: both handlers
  -- end in 0x5583F0, which writes the layer's hide mask (+0x134) and its nodes' draw flag (+0x7C bit 2) and nothing
  -- else, while IS_OPEN_LAYER (0xD14E00) reads the instance state byte (+0x50) and GET_CREATE_LAYER_NUM (0xD15880) the
  -- layer table; IS_LAYER_VISIBLE (0xCEB940 -> 0x55ADF0) walks the node parents, so every shown answer goes (owner log
  -- 2026-12-01: each hide of a plate loop asked every open / count again, ~1.7 k commands a frame on the plate).
  -- Answers are kept only once the cache is up (first use, from a callback) and a frame entry ran since: before that,
  -- and in a menu with no Step / PostStep, every call asks.
  local layers = {}
  H.layers = layers
  local HERE = H.script and H.script() or nil
  local NO_INSTANCE = {}             -- the key of a call made without an instance
  local records = {}                 -- layer -> { stamp, shown_stamp, open = {}, shown = {}, count }
  local stamp = 0                    -- bumped whenever every kept answer is dropped
  local shown_stamp = 0              -- bumped whenever the kept shown answers are dropped (a show or hide)
  local version = 0                  -- bumped at either drop (VRFW.host.layers.version)
  local post_layers_pending = false  -- a post-slot open, close, regroup or animation runs later in this frame
  local post_shown_pending = false   -- a post-slot show or hide runs later in this frame
  local layers_state = nil           -- nil = not started, false = cannot keep answers here, true = up
  local ticking = false              -- a frame entry ran since the cache started (or the menu came up)
  local C = VRFW.commands

  local function forget_all()
    stamp = stamp + 1
    version = version + 1
  end

  local function forget_shown()
    shown_stamp = shown_stamp + 1
    version = version + 1
  end

  local function record_of(layer)
    local r = records[layer]
    if r == nil then
      r = { stamp = -1, shown_stamp = -1, open = {}, shown = {}, count = nil }
      records[layer] = r
    end
    if r.stamp ~= stamp then
      local open = r.open
      for k in pairs(open) do open[k] = nil end
      r.count = nil
      r.stamp = stamp
      r.shown_stamp = -1
    end
    if r.shown_stamp ~= shown_stamp then
      local shown = r.shown
      for k in pairs(shown) do shown[k] = nil end
      r.shown_stamp = shown_stamp
    end
    return r
  end

  -- what a layer command tells the cache (watch): through funcLuaMenuCommand it ran now, through
  -- funcLuaMenuPostCommand it runs later in this frame. A later show or hide changes only the shown answers (its
  -- handlers write the hide mask and the draw flag, see above), so the open, count and exists answers stay kept; a later
  -- open, close, regroup or animation can open, close or create instances, so no answer is kept until the next frame
  -- entry. Until 2026-12-02 any post-slot command stopped every answer for the rest of the frame: the plate's paging
  -- frames asked IS_OPEN_LAYER and IS_EXIST_LAYER for every badge slot at each visibility pass (owner log 2026-12-01).
  local function layers_change_later()
    forget_all()
    post_layers_pending = true
  end

  local function shown_change_later()
    forget_shown()
    post_shown_pending = true
  end

  -- the commands that can open, close or regroup a layer (every answer goes) and those that only show or hide one
  local LAYER_WATCH = { "OPEN_LAYER", "OPEN_LAYER_ARRAY", "CLOSE_LAYER", "CLOSE_LAYER_ARRAY", "ON_CHANGE_LAYER_GROUP",
    "SUSPEND_LAYER_GROUP", "RESUME_LAYER_GROUP", "PLAY_ANIME_TYPE" }
  local SHOWN_WATCH = { "SET_LAYER_VISIBLE", "LAYER_VISIBLE_ALL" }

  local function layers_start()
    layers_state = false
    if HERE == nil or type(H.on) ~= "function" then
      return
    end
    local menu, post = slot_of(true), slot_of("post")
    if not install(menu) then
      return
    end
    install(post)
    for _, name in ipairs(LAYER_WATCH) do
      menu.watch[C[name]] = forget_all
      post.watch[C[name]] = layers_change_later
    end
    for _, name in ipairs(SHOWN_WATCH) do
      menu.watch[C[name]] = forget_shown
      post.watch[C[name]] = shown_change_later
    end
    local id = "VRFW.host.layers"
    local function on(point, fn, create)
      H.on(HERE, point, { id = id, phase = "before", fn = fn, create = create })
    end
    for _, point in ipairs({ "OnSetupLayer", "OnOpenLayer", "OnOpenEndLayer", "OnCloseLayer", "OnCloseEndLayer",
      "OnUpdateLayer", "OnChangeLayerGroup" }) do
      on(point, forget_all, true)
    end
    on("FinalizeMenu", function() forget_all(); ticking = false end, true)
    -- the per-frame entry (Step, or PostStep in a script with no Step: VRFW.host remaps it; never created) asks the
    -- game nothing: it only notes that the menu runs and drops the answers a post-slot layer command changed, once
    on("Step", function()
      ticking = true
      if post_layers_pending then
        post_layers_pending = false
        forget_all()
      end
      if post_shown_pending then
        post_shown_pending = false
        forget_shown()
      end
    end, false)
    -- another menu opened or closed (a parent's or a child's layers can change with it)
    local presence = VRFW.menu and VRFW.menu.presence
    if presence ~= nil and type(presence.on_change) == "function" then
      presence.on_change(id, forget_all)
    end
    layers_state = true
  end

  -- true when the open, count and exists answers can be kept now
  local function keeps()
    if layers_state == nil then
      layers_start()
    end
    return layers_state and ticking and not post_layers_pending
  end

  -- true when the shown answers can be kept now (and so every answer)
  local function keeps_shown()
    return keeps() and not post_shown_pending
  end

  local function ask(id, layer, instance)
    if instance == nil then
      return H.menu_command(id, layer)
    end
    return H.menu_command(id, layer, instance)
  end

  --- VRFW.host.layers.open(layer[, instance]): true when instance `instance` of layer `layer` is open (CMND_IS_OPEN_LAYER, asked once and again only after something can change it). For layers only this menu's own scripts open and close. Call only from OnInit, Step or another callback.
  function layers.open(layer, instance)
    if not keeps() then
      return ask(C.IS_OPEN_LAYER, layer, instance) == true
    end
    local r = record_of(layer)
    local key = instance == nil and NO_INSTANCE or instance
    local v = r.open[key]
    if v == nil then
      v = ask(C.IS_OPEN_LAYER, layer, instance) == true
      r.open[key] = v
    end
    return v
  end

  --- VRFW.host.layers.shown(layer[, instance]): true when instance `instance` of layer `layer` is visible (CMND_IS_LAYER_VISIBLE, asked once and again only after something can change it). For layers only this menu's own scripts show and hide. Call only from OnInit, Step or another callback.
  function layers.shown(layer, instance)
    if not keeps_shown() then
      return ask(C.IS_LAYER_VISIBLE, layer, instance) == true
    end
    local r = record_of(layer)
    local key = instance == nil and NO_INSTANCE or instance
    local v = r.shown[key]
    if v == nil then
      v = ask(C.IS_LAYER_VISIBLE, layer, instance) == true
      r.shown[key] = v
    end
    return v
  end

  --- VRFW.host.layers.count(layer): the instances layer `layer` has (CMND_GET_CREATE_LAYER_NUM, 0 when it answers none; asked once and again only after something can change it). Call only from OnInit, Step or another callback.
  function layers.count(layer)
    if not keeps() then
      return tonumber(H.menu_command(C.GET_CREATE_LAYER_NUM, layer)) or 0
    end
    local r = record_of(layer)
    local v = r.count
    if v == nil then
      v = tonumber(H.menu_command(C.GET_CREATE_LAYER_NUM, layer)) or 0
      r.count = v
    end
    return v
  end

  --- VRFW.host.layers.forget(): drops every kept answer, for a change the cache cannot see (a layer another VM shows). Call only from OnInit, Step or another callback.
  function layers.forget()
    forget_all()
  end

  --- VRFW.host.layers.version(): a number that changes whenever the kept answers are dropped (nil while answers are not kept), so a script can keep what it derives from layer states with the same key. Call only from OnInit, Step or another callback.
  function layers.version()
    if not keeps_shown() then
      return nil
    end
    return version
  end

  -- Layers this menu has (CMND_IS_EXIST_LAYER 0xD14B60: instance 0 is in the menu's layer table). A layer found is
  -- kept for the VM (a menu's layers stay while its VM lives). A layer not found (its layout still loading, or a layer
  -- of another menu: the move badge slots of every badge row asked ~12 k times a second on the plate, owner log
  -- 2026-12-01) is asked again only after the kept layer answers were all dropped (an open, close, layer callback or
  -- menu change: what comes with a layout that loads); while answers cannot be kept, every call asks.
  local layers_found, layers_missing = {}, {}

  --- VRFW.host.layer_exists(layer): true when this menu has layer `layer` (CMND_IS_EXIST_LAYER; true kept for the VM, false kept until the layer answers are dropped). Call only from OnInit, Step or another callback.
  function H.layer_exists(layer)
    if layers_found[layer] then
      return true
    end
    local kept = keeps()
    if kept and layers_missing[layer] == stamp then
      return false
    end
    local found = H.menu_command(VRFW.commands.IS_EXIST_LAYER, layer) == true
    if found then
      layers_found[layer] = true
      layers_missing[layer] = nil
    elseif kept then
      layers_missing[layer] = stamp
    end
    return found
  end

  --- VRFW.host.install_at_init(install): wraps this script's OnInit so install() runs first, once the script is up. Safe at load.
  function H.install_at_init(install)
    local prev = OnInit
    OnInit = function(...)
      install()
      if prev ~= nil then
        return prev(...)
      end
    end
    VRFW.host.record_wrapper(OnInit, prev)
    return true
  end

  -- The census counts every command of every menu, not only those of a slot a mod hooks: with the switch on, both
  -- command slots get the dispatcher at OnInit (the 2026-11-28 storms ran in menus no mod hooks, so no census line).
  -- With a frame budget, the census also counts this menu's frames (its Step, or PostStep where the script has none;
  -- never created): that handler asks the game nothing.
  H.install_at_init(function()
    if census_on() then
      install(slot_of(false))
      install(slot_of(true))
      local here = H.script and H.script() or nil
      if census.frame_budget ~= nil and here ~= nil and type(H.on) == "function" then
        H.on(here, "Step", { id = "VRFW.host.census_frames", phase = "before", fn = census_frame, create = false })
      end
    end
  end)
end
