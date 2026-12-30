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
  -- A frame is a game frame (CMND_VRFW_FRAME_NUMBER), read at this menu's Step and every FRAME_CHECK counted commands.
  -- Until 2026-12-09 only the menu's Step ended a frame: a script that skips its Step (the BasicQOL technique preview
  -- while its cut-in plays) merged hundreds of frames into one burst (owner log 17:55:41, 832 frames of one command
  -- each read as «a burst of 1815 commands»). Up to FRAME_CHECK commands of a new frame may still count in the frame
  -- before it when no Step ran between them.
  local FRAME_CHECK = 64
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
    c.frame_no, c.frame_check = nil, FRAME_CHECK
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
  -- Between them comes the first line of the same file in another function that led there, so a file's own command
  -- wrapper (a graft block's Cmd) names the piece that called it ("975_03_vic:827 < 975_03_vic:2140 < 006_paint.lua:91"):
  -- until 2026-12-06 every command of a graft block read as its wrapper's one line (owner log 17:09:49, `975_03_vic:827`
  -- named no piece of the player page).
  local function census_caller()
    local first, first_source, first_defined, inner = nil, nil, nil, nil
    for level = 3, CENSUS_DEPTH do
      local info = census_debug.getinfo(level, "Sl")
      if info == nil then
        break
      end
      local source = tostring(info.short_src)
      if info.what ~= "C" and not source:find("085_command_hooks", 1, true) then
        local line = source .. ":" .. tostring(info.currentline)
        if first == nil then
          first, first_source, first_defined = line, source, info.linedefined
        elseif source ~= first_source then
          return first .. (inner and (" < " .. inner) or "") .. " < " .. line
        elseif inner == nil and info.linedefined ~= first_defined then
          inner = line
        end
      end
    end
    if first == nil then
      return "?"
    end
    return inner and (first .. " < " .. inner) or first
  end

  local census_window_callers

  -- The number of the running game frame (CMND_VRFW_FRAME_NUMBER), nil when the loader answers none (no frames marked:
  -- this menu's Step alone ends a frame then). The read passes this VM's dispatcher: reading_frame keeps it uncounted.
  local reading_frame = false
  local function frame_number()
    local f = _ENV.funcLuaCommand
    if type(f) ~= "function" then
      return nil
    end
    reading_frame = true
    local ok, n = pcall(f, VRFW.commands.VRFW_FRAME_NUMBER)
    reading_frame = false
    if ok and type(n) == "number" and n > 0 then
      return n
    end
    return nil
  end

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
      census.frame_no = frame_number()
      census.frame_check = FRAME_CHECK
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
    if reading_frame then
      return                         -- the census's own frame read
    end
    census.frame_check = census.frame_check - 1
    if census.frame_check <= 0 then
      census.frame_check = FRAME_CHECK
      local now = frame_number()
      if now ~= nil and now ~= census.frame_no then
        if census.frame_no ~= nil then
          census_burst()             -- a game frame ended with no Step of this menu
        end
        census.frame_no = now
      end
    end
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

  -- the arguments a handler passes on, without the trailing nils past the call's own count `n`: a handler that
  -- names its parameters (nxt(id, layer, idx, ...)) must not turn a one-argument call into a two-argument one, since
  -- a command that reads an optional argument takes an explicit nil as a value
  local function trimmed(n, ...)
    local m = select("#", ...)
    if m <= n or select(m, ...) ~= nil then
      return ...
    end
    local args = pack(...)
    while m > n and args[m] == nil do
      m = m - 1
    end
    return unpack(args, 1, m)
  end

  local run

  -- The results of the command under the dispatcher as they are (no table: every hooked command call passes here).
  local function finish_real(s, before, ok, ...)
    s.passing = before
    if not ok then
      error((...), 0)
    end
    return ...
  end

  -- What the call under a handler answered: kept for a handler that fails after it (`call.count`, nil until it answered).
  local function keep(call, ...)
    local count = select("#", ...)
    call.count = count
    if count <= 2 then
      call.first, call.second = ...
    else
      call.all = pack(...)
    end
    return ...
  end

  local function kept(call)
    if call.count == 0 then
      return
    elseif call.count == 1 then
      return call.first
    elseif call.count == 2 then
      return call.first, call.second
    end
    return unpack(call.all, 1, call.count)
  end

  -- The arguments a handler call keeps as they are; a call with more puts them in a table.
  local PLAIN_ARGS = 8

  -- The results of handler `h` (link k of the chain); a failed handler is left out of the call, whose arguments are
  -- a1..a8 (`count` of them) or, when there are more, `args`.
  local function finish_handler(s, list, k, real, n, call, args, count, a1, a2, a3, a4, a5, a6, a7, a8, ok, ...)
    if ok then
      return ...
    end
    if call.called and call.count == nil then
      error((...), 0)                -- The command under the handler failed: its error goes on.
    end
    local h = list[k]
    if not h.failed then
      h.failed = true
      log("handler of", h.owner, "failed on", crc_text(a1), tostring((...)))
    end
    if call.called then
      return kept(call)
    end
    if args ~= nil then
      return run(s, list, k + 1, real, n, unpack(args, 1, count))
    end
    return run(s, list, k + 1, real, n, trimmed(count, a1, a2, a3, a4, a5, a6, a7, a8))
  end

  -- handler k of the chain, then the command function under the dispatcher; `n` is the call's own argument count
  run = function(s, list, k, real, n, ...)
    local h = list[k]
    if h == nil then
      local before = s.passing
      s.passing = (...)
      return finish_real(s, before, pcall(real, ...))
    end
    local call = { called = false, count = nil }
    local function nxt(...)
      call.called = true
      return keep(call, run(s, list, k + 1, real, n, trimmed(n, ...)))
    end
    local count = select("#", ...)
    local args = count > PLAIN_ARGS and pack(...) or nil
    local a1, a2, a3, a4, a5, a6, a7, a8 = ...
    return finish_handler(s, list, k, real, n, call, args, count, a1, a2, a3, a4, a5, a6, a7, a8, pcall(h.fn, nxt, ...))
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
    return run(s, list, 1, real, select("#", ...), ...)
  end

  -- the results of a watched command, once its observer was told it ran
  local function watched(watch, c, layer, ...)
    watch(c, layer)
    return ...
  end

  -- the function under every recorded wrapper of `fn` (VRFW.host.record_wrapper)
  local function innermost(fn)
    local seen = {}
    while VRFW.host.wrapper_of[fn] ~= nil and not seen[fn] do
      seen[fn] = true
      fn = VRFW.host.wrapper_of[fn]
    end
    return fn
  end

  -- Puts the dispatcher on the slot's global. Still on it (the dispatcher, or recorded wrappers over it): nothing.
  -- A menu VM outlives its script objects: one loaded again registers a fresh command function, so the dispatcher
  -- goes on that one and the game's function under it (s.base) becomes the fresh one; a stale one stays nowhere.
  local function install(s)
    local current = _ENV[s.name]
    if type(current) ~= "function" then
      return false
    end
    if s.top ~= nil and VRFW.host.runs_over(current, s.top) then
      return true
    end
    local real = current
    s.base = innermost(real)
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
    return run(s, NO_HANDLERS, 1, base, select("#", ...), ...)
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

  -- True once the ModLoader's Lua commands answer; checked until then, never again after.
  local commands_on = false

  --- VRFW.host.commands_on(): true once the ModLoader's Lua commands (CMND_VRFW_*) answer. The loader's init runs beside the game's boot, so the first title menus can step before it: a CMND_VRFW_* command then gets the game's own `false`, not the loader's answer. Call only from OnInit, Step or another callback.
  function H.commands_on()
    if not commands_on then
      commands_on = type(H.command(VRFW.commands.VRFW_LOADER_VERSION)) == "number"
    end
    return commands_on
  end

  -- Why a config value of the wrong type came: read before the loader's commands answer (the game's `false`), or a
  -- value of another type in options.toml / config.toml.
  local function wrong_type(kind, first)
    if first == false and not H.commands_on() then
      return "was read before VRFW's Lua commands are on (the loader's init is still running)"
    end
    return "must be a " .. kind .. ", got " .. type(first)
  end

  -- Raises the error of a config value `key` of `mod` that is missing or not of `kind`, naming both.
  local function config_value(mod, key, kind, first, ...)
    if first == nil then
      error("options.toml of " .. tostring(mod) .. " lacks [config] value " .. tostring(key), 3)
    end
    if kind ~= nil and type(first) ~= kind then
      error("options.toml of " .. tostring(mod) .. ": " .. tostring(key) .. " " .. wrong_type(kind, first), 3)
    end
    return first, ...
  end

  --- VRFW.host.config(mod, key[, kind]): the value of `key` (`<section>.<name>`, options.toml [config.<section>] with the player's config.toml override) of mod `mod`; an array answers its items. No default (a key that is missing or an empty array answers nil): a missing value, or one that is not of type `kind` ("number", "string", "boolean") when given, raises an error naming the mod and the key. Call only from OnInit, Step or another callback.
  function H.config(mod, key, kind)
    return config_value(mod, key, kind, H.command(VRFW.commands.VRFW_CONFIG_GET, mod, key))
  end

  -- The logger of the config values that are missing or of the wrong type, made at the first one.
  local config_log = nil

  -- Logs once per mod and key why config value `key` of `mod` cannot be used.
  local function config_problem(mod, key, why)
    config_log = config_log or VRFW.logger.new("config")
    config_log.once(tostring(mod) .. ":" .. tostring(key), "ERROR options.toml of", tostring(mod), "[config]",
      tostring(key), why)
  end

  -- The values of config `key` of `mod`, or nil (logged once) when the first is missing and `required`, or is not of `kind`.
  local function config_checked(mod, key, kind, required, first, ...)
    if first == nil then
      if required then
        config_problem(mod, key, "is missing: the feature that reads it is off")
      end
      return nil
    end
    if kind ~= nil and type(first) ~= kind then
      config_problem(mod, key, wrong_type(kind, first) .. ": not used")
      return nil
    end
    return first, ...
  end

  --- VRFW.host.config_or_warn(mod, key[, kind]): VRFW.host.config without the error, for code that runs inside a retail callback: a missing value, or one not of type `kind`, is logged once (mod and key) and answers nil, so the feature that reads it switches itself off. Call only from OnInit, Step or another callback.
  function H.config_or_warn(mod, key, kind)
    return config_checked(mod, key, kind, true, H.command(VRFW.commands.VRFW_CONFIG_GET, mod, key))
  end

  --- VRFW.host.config_optional(mod, key[, kind]): a config value that may be absent by design (one entry of a per-item table, a list that may be empty): nil when missing or an empty array, nil and one logged error when it is not of type `kind`; an array answers its items. Call only from OnInit, Step or another callback.
  function H.config_optional(mod, key, kind)
    return config_checked(mod, key, kind, false, H.command(VRFW.commands.VRFW_CONFIG_GET, mod, key))
  end

  -- The logger of the missing text rows, made at the first one.
  local text_log = nil
  -- The ids found missing in this VM (logged once; later calls answer "" without asking the game), the text ids of
  -- the names resolved so far (the text index does not change while the game runs) and the text ids whose row exists
  -- and is empty (asked once).
  local text_missing, text_ids, text_empty = {}, {}, {}

  -- Warns once per id in this VM that text `id` is shown empty; returns "".
  local function no_text(id, why)
    text_missing[id] = true
    text_log = text_log or VRFW.logger.new("text")
    text_log.warn(tostring(id), why, "shown empty")
    return ""
  end

  -- Whether text id `text_id`, which the game answered "", has no row: the game answers "" for an id without a row
  -- too, so VRFW's text lookup (CMND_VRFW_TEXT_GET's second answer) tells them apart. An id it cannot judge (the lookup
  -- off) counts as an empty row, asked once like one.
  local function no_row(text_id)
    local _, found = H.command(VRFW.commands.VRFW_TEXT_GET, text_id)
    if found ~= false then
      text_empty[text_id] = true
    end
    return found == false
  end

  -- The text id of `id`: a number as it is, a name through CMND_VRFW_TEXT_ID (the text type's one key resolver:
  -- mod keys with their collision ids, `table:label`, bare labels); nil when unknown.
  local function text_id_of(id)
    if type(id) == "number" then
      return id
    end
    local known = text_ids[id]
    if known ~= nil then
      return known
    end
    local n = H.command(VRFW.commands.VRFW_TEXT_ID, id)
    if type(n) == "number" and n ~= 0 then
      text_ids[id] = n
      return n
    end
    return nil
  end

  --- VRFW.host.text(id): the text of text row `id` (its name or key, or its text id as a number) in the player's
  --- language; "" when `id` is nil, unknown or has no row (a number with no row too), a warning once per id in the VM. The one text reader of the
  --- menu scripts. Call only from OnInit, Step or another callback.
  function H.text(id)
    local usable = type(id) == "number" or type(id) == "string"
    local key = usable and id or tostring(id)
    if text_missing[key] then
      return ""
    end
    if not usable then
      return no_text(key, "no text id")
    end
    local text_id = text_id_of(id)
    if not text_id then
      return no_text(id, "unknown text key")
    end
    local t = H.command(VRFW.commands.TEXT_GET, text_id)
    if type(t) ~= "string" or (t == "" and not text_empty[text_id] and no_row(text_id)) then
      return no_text(id, "no text row")
    end
    return t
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
  -- OnCloseEndLayer / OnUpdateLayer / OnChangeLayerGroup; a list view's row shows and hides with OnListLayerAllUpdated), another menu opening or closing with the menu event
  -- VRFW.menus_changed (VRFW.menu.presence). After a layer command through funcLuaMenuPostCommand (run later in the
  -- frame) the answers are dropped once more at the next frame entry. A change none of these see (a layer another VM
  -- shows) needs VRFW.host.layers.forget(). The polls it replaced asked the same three commands up to ~100 k times a
  -- second on the player plate (audit 2026-11-29 P1/P2); the per-frame drop it had first asked them again ~1.3 k times
  -- a second (owner log 2026-11-29 16:39).
  -- A show or hide (SET_LAYER_VISIBLE 0xCE8AB0, LAYER_VISIBLE_ALL 0xCE8870) drops only the shown answers: both handlers
  -- end in 0x558A30, which writes the layer's hide mask (+0x134) and its nodes' draw flag (+0x7C bit 2) and nothing
  -- else, while IS_OPEN_LAYER (0xD11C80) reads the instance state byte (+0x50) and GET_CREATE_LAYER_NUM (0xD12700) the
  -- layer table; IS_LAYER_VISIBLE (0xCE8750 -> 0x55B430) walks the node parents, so every shown answer goes (owner log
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
  local open_version = 0             -- bumped when open answers go, not at a show or hide (VRFW.host.layers.open_version)
  local post_layers_pending = false  -- a post-slot open, close, regroup or animation runs later in this frame
  local post_shown_pending = false   -- a post-slot show or hide runs later in this frame
  local layers_state = nil           -- nil = not started, false = cannot keep answers here, true = up
  local ticking = false              -- a frame entry ran since the cache started (or the menu came up)
  local tick_wrap = nil              -- a script with no host and no frame entry yet: wraps it once it has one
  local C = VRFW.commands

  local function forget_all()
    stamp = stamp + 1
    version = version + 1
    open_version = open_version + 1
  end

  local function forget_shown()
    shown_stamp = shown_stamp + 1
    version = version + 1
  end

  -- Layers this menu has (CMND_IS_EXIST_LAYER, H.layer_exists below): found ones kept for the VM, a missing one with the
  -- exists stamp it was asked at.
  local layers_found, layers_missing = {}, {}
  -- Bumped when a layer may have come into the menu without a callback of its own: a layer group change, an update
  -- callback, the menu's end, another menu opening or closing, or VRFW.host.layers.forget(). An open, close or animation
  -- of a layer brings no new layer, so it leaves the missing answers alone.
  local exists_stamp = 0

  local function forget_exists()
    exists_stamp = exists_stamp + 1
  end

  -- every answer and the missing-layer answers go (a change that can bring a layer into the menu)
  local function forget_with_layers()
    forget_all()
    forget_exists()
  end

  -- A callback of one layer (the engine set up, opened or closed that layer): its open, count and exists answers go,
  -- the other layers' stay (IS_OPEN_LAYER reads the instance's own state byte, GET_CREATE_LAYER_NUM the layer's own
  -- table entry); every shown answer goes (IS_LAYER_VISIBLE walks the node parents, which can be another layer's).
  -- Until 2026-12-03 each callback dropped every answer: a player change on the plate (a dozen move rows opening) asked
  -- the page's other layers again after each one (owner log 2026-12-03, Player Bank, 10-23 k commands a change).
  local function forget_layer(layer)
    if type(layer) ~= "number" then
      forget_with_layers()
      return
    end
    local r = records[layer]
    if r ~= nil then
      local open = r.open
      for k in pairs(open) do open[k] = nil end
      r.count = nil
    end
    layers_missing[layer] = nil
    open_version = open_version + 1
    forget_shown()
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
  local LAYER_WATCH = { "OPEN_LAYER", "OPEN_LAYER_ARRAY", "CLOSE_LAYER", "CLOSE_LAYER_ARRAY", "PLAY_ANIME_TYPE" }
  local GROUP_WATCH = { "ON_CHANGE_LAYER_GROUP", "SUSPEND_LAYER_GROUP", "RESUME_LAYER_GROUP" }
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
    -- a layer group change can bring layers into the menu: the missing-layer answers go too
    for _, name in ipairs(GROUP_WATCH) do
      menu.watch[C[name]] = forget_with_layers
      post.watch[C[name]] = function()
        layers_change_later()
        forget_exists()
      end
    end
    for _, name in ipairs(SHOWN_WATCH) do
      menu.watch[C[name]] = forget_shown
      post.watch[C[name]] = shown_change_later
    end
    local id = "VRFW.host.layers"
    -- A script with a framework host runs host.on handlers; one without (team_dock_common_top_menu) never does, so its
    -- callbacks are wrapped as globals instead. Until 2026-12-06 such a script never counted a frame: its answers were
    -- never kept and VRFW.host.layers.version stayed nil, so the top bar there read the whole game state every
    -- CHECK_EVERY frames, session and slot commands included (owner log 2026-12-06, ~20 reads a second for minutes).
    local hosts = H.hosts
    local host_up = type(hosts) == "table" and hosts[HERE] ~= nil and hosts[HERE].active == true
    local function on(point, fn, create)
      if host_up then
        H.on(HERE, point, { id = id, phase = "before", fn = fn, create = create })
        return
      end
      H.wrap_once(point, id, function(nxt, ...)
        fn(...)
        return nxt(...)
      end, { create = create })
    end
    for _, point in ipairs({ "OnSetupLayer", "OnOpenLayer", "OnOpenEndLayer", "OnCloseLayer", "OnCloseEndLayer" }) do
      on(point, forget_layer, true)
    end
    -- a group change or an update callback can touch several layers: every answer goes
    for _, point in ipairs({ "OnUpdateLayer", "OnChangeLayerGroup" }) do
      on(point, forget_with_layers, true)
    end
    -- a list view shows and hides its row instances itself (no script call, no layer callback), then calls this
    on("OnListLayerAllUpdated", forget_shown, true)
    on("FinalizeMenu", function() forget_with_layers(); ticking = false end, true)
    -- the per-frame entry (Step, or PostStep in a script with no Step: VRFW.host remaps it; never created) asks the
    -- game nothing: it only notes that the menu runs and drops the answers a post-slot layer command changed, once
    local function tick()
      ticking = true
      if post_layers_pending then
        post_layers_pending = false
        forget_all()
      end
      if post_shown_pending then
        post_shown_pending = false
        forget_shown()
      end
    end
    if host_up then
      on("Step", tick, false)
    else
      tick_wrap = function()
        return H.wrap("Step", function(game_step)
          return function(...)
            tick()
            return game_step(...)
          end
        end, { id = id .. ".tick", stem = HERE })
      end
      -- a script whose frame entry comes later (the top bar gives a screen with none its own Step at OnInit): the wrap
      -- is tried again at the next ask (keeps)
      if tick_wrap() then
        tick_wrap = nil
      end
    end
    -- another menu opened or closed (a parent's or a child's layers can change with it)
    local presence = VRFW.menu and VRFW.menu.presence
    if presence ~= nil and type(presence.on_change) == "function" then
      presence.on_change(id, forget_with_layers)
    end
    layers_state = true
  end

  -- true when the open, count and exists answers can be kept now
  local function keeps()
    if layers_state == nil then
      layers_start()
    elseif tick_wrap ~= nil and (type(_ENV.Step) == "function" or type(_ENV.PostStep) == "function") and tick_wrap() then
      tick_wrap = nil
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
    forget_with_layers()
  end

  --- VRFW.host.layers.version(): a number that changes whenever the kept answers are dropped (nil while answers are not kept), so a script can keep what it derives from layer states with the same key. Call only from OnInit, Step or another callback.
  function layers.version()
    if not keeps_shown() then
      return nil
    end
    return version
  end

  --- VRFW.host.layers.open_version(): like VRFW.host.layers.version, but unchanged by a show or hide (SET_LAYER_VISIBLE, a list view's own row shows): it changes only when a layer may have opened, closed, loaded or changed group, so a script can keep what it derives from open and loading states (CMND_IS_LOADING_LAYER) across a menu that shows or hides layers every frame. nil while answers are not kept. Call only from OnInit, Step or another callback.
  function layers.open_version()
    if not keeps() then
      return nil
    end
    return open_version
  end

  -- Layers this menu has (CMND_IS_EXIST_LAYER 0xD119E0: instance 0 is in the menu's layer table). A layer found is
  -- kept for the VM (a menu's layers stay while its VM lives). A layer not found (its layout still loading, or a layer
  -- of another menu: the move badge slots of every badge row asked ~12 k times a second on the plate, owner log
  -- 2026-12-01) is asked again only after a callback of that layer (a layout that loads sets its instances up) or a
  -- change that can bring layers in (exists_stamp: a layer group change, an update callback, a menu change, the menu's
  -- end); while answers cannot be kept (before the first frame entry), every call asks. Until 2026-12-03 every open,
  -- close or animation of any layer dropped the missing answers: the plate's badge slot sweep asked IS_EXIST_LAYER of
  -- every other menu's slot again after each row fill (owner log 2026-12-03 09:43, 290_01 move badges line 296).
  -- (layers_found / layers_missing are declared above forget_layer.)

  --- VRFW.host.layer_exists(layer): true when this menu has layer `layer` (CMND_IS_EXIST_LAYER; true kept for the VM, false kept until a callback of that layer or a change that can bring layers in). Call only from OnInit, Step or another callback.
  function H.layer_exists(layer)
    if layers_found[layer] then
      return true
    end
    keeps()                                     -- starts the cache on first use
    local kept = layers_state == true and ticking
    if kept and layers_missing[layer] == exists_stamp then
      return false
    end
    local found = H.menu_command(VRFW.commands.IS_EXIST_LAYER, layer) == true
    if found then
      layers_found[layer] = true
      layers_missing[layer] = nil
    elseif kept then
      layers_missing[layer] = exists_stamp
    end
    return found
  end

  --- VRFW.host.install_at_init(install): wraps this script's OnInit so install() runs first, once the script is up. Safe at load.
  --- During a patch run the wrap waits for the host's settle (VRFW.host.init_installs), so a later patch file that emits
  --- OnInit again (a graft's redefined function) cannot drop it.
  function H.install_at_init(install)
    if type(H.init_installs) == "table" then
      H.init_installs[#H.init_installs + 1] = install
      return true
    end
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

  --- Internal: Puts the dispatcher back on every command slot of this VM whose live function lost it (a script object
  --- loaded again registers fresh command functions after its patch files ran). The host's settle runs it at each
  --- script object's OnInit, before any other OnInit code: once per open, no frame cost. The census counts every
  --- command of every menu, not only those of a slot a mod hooks: with the switch on, both command slots get the
  --- dispatcher (the 2026-11-28 storms ran in menus no mod hooks, so no census line); with a frame budget, it also
  --- counts this menu's frames (its Step, or PostStep where the script has none; never created), asking the game nothing.
  function H.rehook_commands()
    if census_on() then
      slot_of(false)
      slot_of(true)
      local here = H.script and H.script() or nil
      if census.frame_budget ~= nil and here ~= nil and type(H.on) == "function" then
        H.on(here, "Step", { id = "VRFW.host.census_frames", phase = "before", fn = census_frame, create = false })
      end
    end
    for _, s in pairs(SLOTS) do
      install(s)
    end
  end
end
