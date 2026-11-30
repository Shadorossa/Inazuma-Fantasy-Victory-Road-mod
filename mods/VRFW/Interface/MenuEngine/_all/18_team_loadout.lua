-- Internal:
-- lua_patch.scope: used
-- Team loadouts: each team keeps what its players carry; the team made active gets its own values back (docs/framework/team-loadout.md).
if VRFW.team_loadout == nil then
  local TL = { fields = {}, source = nil }
  --- Advanced: State of the team loadout fields and their source.
  VRFW.team_loadout = TL

  local C = {
    STATE = VRFW.commands.VRFW_TEAM_LOADOUT_STATE,
    MEMBERS = VRFW.commands.VRFW_TEAM_LOADOUT_MEMBERS,
    ACTIVATE = VRFW.commands.VRFW_TEAM_LOADOUT_ACTIVATE,
    GET = VRFW.commands.VRFW_TEAM_LOADOUT_GET,
    PUT = VRFW.commands.VRFW_TEAM_LOADOUT_PUT,
    DROP = VRFW.commands.VRFW_TEAM_LOADOUT_DROP,
    RELEASE = VRFW.commands.VRFW_TEAM_LOADOUT_RELEASE,
    SHOW = VRFW.commands.VRFW_TEAM_LOADOUT_SHOW,
    SHOWN = VRFW.commands.VRFW_TEAM_LOADOUT_SHOWN,
    VIEW = VRFW.commands.VRFW_TEAM_LOADOUT_VIEW,
    MENU_EXISTS = VRFW.commands.IS_EXIST_MENU_OBJECT,
    KEEP_GONE = VRFW.commands.VRFW_TEAM_LOADOUT_KEEP_GONE,
    VS_TEAM = VRFW.commands.GET_VS_USE_TEAM_SET,
    REF_GET = VRFW.commands.VRFW_PLAYER_BUILD_REF_GET,
    REF_PUT = VRFW.commands.VRFW_PLAYER_BUILD_REF_PUT,
    EXTRA_CREATE = VRFW.commands.VRFW_PLAYER_BUILD_EXTRA_CREATE,
    EXTRA_DELETE = VRFW.commands.VRFW_PLAYER_BUILD_EXTRA_DELETE,
    EXTRA_FIND = VRFW.commands.VRFW_PLAYER_BUILD_EXTRA_FIND,
    EXTRA_LIST = VRFW.commands.VRFW_PLAYER_BUILD_EXTRA_LIST,
    RENAME = VRFW.commands.VRFW_PLAYER_BUILD_RENAME,
  }
  local OWN_SIDE = 0 -- the side a team switch writes: the player's own team
  --- Advanced: A field's apply answer: a part was refused because another player holds it (an item, a move copy).
  TL.BLOCKED = "blocked"
  local LINEUP = VRFW.name_ids.team_dock_formation_menu -- the lineup screen: the players wear the team it shows

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW.team_loadout")
    logger(...)
  end
  --- Advanced: Log function of the team loadout.
  TL.log = log

  local function call(id, ...)
    return VRFW.host.command(id, ...)
  end

  local function hex(handle)
    return string.format("%08X", VRFW.ids.unsigned_or(handle, 0))
  end

  local function handle_of(word)
    return tonumber(word, 16)
  end

  local function split(text)
    local out = {}
    for w in tostring(text or ""):gmatch("[^,]+") do
      out[#out + 1] = w
    end
    return out
  end

  --- Internal: Registers a mod's per-player field `key` = "<Mod>.<name>": spec.collect(member, team) gives the value (one line
  --- of text or a number, nil = none), spec.apply(side, member, value, team) writes it, spec.default(member, team)
  --- (optional) writes what a player gets in a team that has no value of him yet, spec.leave(member, team) (optional) writes
  --- what a player carries once he left the active team for none of the new one. An online mod's team payload fields take the same shape.
  --- spec.apply answers TL.BLOCKED when a part was refused because another player holds it (an item, a move copy).
  --- spec.begin() / spec.finish() (optional) run once around every switch that writes a player (a batch: one read cache,
  --- one refresh).
  function TL.field(key, spec)
    if type(key) ~= "string" or not key:find(".", 1, true) or type(spec) ~= "table" then
      return false, "a field needs a key <Mod>.<name> and a spec table"
    end
    if type(spec.collect) ~= "function" or type(spec.apply) ~= "function" then
      return false, "a field needs collect and apply functions"
    end
    if spec.default ~= nil and type(spec.default) ~= "function" then
      return false, "a field's default must be a function"
    end
    for _, name in ipairs({ "leave", "begin", "finish" }) do
      if spec[name] ~= nil and type(spec[name]) ~= "function" then
        return false, "a field's " .. name .. " must be a function"
      end
    end
    TL.fields[key] = { collect = spec.collect, apply = spec.apply, default = spec.default, leave = spec.leave,
      begin = spec.begin, finish = spec.finish }
    return true
  end

  --- Advanced: Sets the source of the teams: spec.key(team set) -> the team's stable key (nil = no team), spec.teams() -> every
  --- team of the save as { { key, number, handles = { charaStHdl } } } (number = the dock the player sees it as, from 1),
  --- spec.migrate() (optional) puts the source's own older per-team records in (TL.keep) before a switch. Optional for
  --- the dock slots (section 6c of docs/framework/team-loadout.md): spec.capacity() -> how many docks the save keeps,
  --- spec.name(number) -> a dock's team name, spec.emblem(number) -> its crest (emblem id), spec.prefix() -> the text every key of the source starts with. Without a
  --- source a team is its team set.
  function TL.set_source(spec)
    if type(spec) ~= "table" or type(spec.key) ~= "function" then
      return false, "a source needs a key function"
    end
    for _, name in ipairs({ "teams", "migrate", "capacity", "name", "emblem", "prefix" }) do
      if spec[name] ~= nil and type(spec[name]) ~= "function" then
        return false, "a source's " .. name .. " must be a function"
      end
    end
    --- Internal: loadout source spec given to the module.
    TL.source = spec
    return true
  end

  local function field_keys()
    local keys = {}
    for k in pairs(TL.fields) do
      keys[#keys + 1] = k
    end
    table.sort(keys)
    return keys
  end

  --- Advanced: The stable key of the team in team set `set`; nil when that set holds no team.
  function TL.team_key(set)
    if type(set) ~= "number" or set < 0 then
      return nil
    end
    if TL.source ~= nil then
      local ok, key = pcall(TL.source.key, set)
      if not ok then
        log("team source failed for team set", set, tostring(key))
        return nil
      end
      return type(key) == "string" and key ~= "" and key or nil
    end
    return "team_set" .. tostring(set)
  end

  --- Advanced: The member handles of team `team` (the playing team when nil) of team set `set`; nil when unreadable.
  function TL.members(set, team)
    local text = call(C.MEMBERS, set, team)
    if type(text) ~= "string" then
      return nil
    end
    local out = {}
    for _, w in ipairs(split(text)) do
      out[#out + 1] = handle_of(w)
    end
    return out
  end

  --- Advanced: The team set of the active team; nil when the game does not answer.
  function TL.active_set()
    local set = call(C.VS_TEAM)
    return (type(set) == "number" and set >= 0) and set or nil
  end

  -- True while the lineup screen is up (this VM is the lineup's, or the menu object exists).
  local function lineup_up()
    return TL.in_lineup == true or VRFW.host.menu_command(C.MENU_EXISTS, LINEUP) == true
  end

  --- Advanced: The team set whose builds the players wear: the team the lineup screen shows while it is up (a dock that
  --- is not the active one), else the active team; nil when the game does not answer. A shown team whose lineup is gone
  --- is forgotten here.
  function TL.playing_set()
    local shown = tonumber(call(C.SHOWN))
    if shown ~= nil and shown >= 0 then
      if lineup_up() and TL.team_key(shown) ~= nil then
        return shown
      end
      call(C.SHOW, -1)
    end
    return TL.active_set()
  end

  --- Internal: Every registered field's value of player `handle` as one record text ("<key>=<value>" lines); nil when none.
  function TL.collect(handle, team)
    local member, lines = { handle = handle }, {}
    for _, key in ipairs(field_keys()) do
      local ok, v = pcall(TL.fields[key].collect, member, team)
      if not ok then
        log("field", key, "collect failed for", hex(handle), tostring(v))
      elseif v ~= nil then
        local text = tostring(v)
        if text:find("\n", 1, true) then
          log("field", key, "value of", hex(handle), "has a line break: left out")
        else
          lines[#lines + 1] = key .. "=" .. text
        end
      end
    end
    return #lines > 0 and table.concat(lines, "\n") or nil
  end

  local function parse(record)
    local values = {}
    for line in tostring(record or ""):gmatch("[^\n]+") do
      local key, value = line:match("^([^=]+)=(.*)$")
      if key ~= nil then
        values[key] = value
      end
    end
    return values
  end

  --- Internal: Writes record `record` on player `handle` for `side` (0 = the player's team); a field the record lacks takes
  --- its default when `fill` is true; a field whose value is the one of record `known` (what he wears now) is not
  --- written. Answers true when a field was blocked (TL.BLOCKED).
  function TL.apply(side, handle, record, team, fill, known)
    local member, values, worn = { handle = handle }, parse(record), parse(known)
    local blocked = false
    for _, key in ipairs(field_keys()) do
      local f, v = TL.fields[key], values[key]
      local ok, e = true, nil
      if v ~= nil then
        if v ~= worn[key] then
          ok, e = pcall(f.apply, side, member, v, team)
          blocked = blocked or (ok and e == TL.BLOCKED)
        end
      elseif fill and f.default ~= nil then
        ok, e = pcall(f.default, member, team)
      end
      if not ok then
        log("field", key, "write failed for", hex(handle), tostring(e))
      end
    end
    return blocked
  end

  -- Each field's optional `name` hook (begin / finish of a switch).
  local function field_hooks(name)
    for _, key in ipairs(field_keys()) do
      local f = TL.fields[key][name]
      if f ~= nil then
        local ok, e = pcall(f)
        if not ok then
          log("field", key, name, "failed:", tostring(e))
        end
      end
    end
  end

  -- A player who left the active team and plays in none of the new one: the fields' leave writes.
  local function leave(handle, team)
    local member = { handle = handle }
    for _, key in ipairs(field_keys()) do
      local f = TL.fields[key]
      if f.leave ~= nil then
        local ok, e = pcall(f.leave, member, team)
        if not ok then
          log("field", key, "leave failed for", hex(handle), tostring(e))
        end
      end
    end
  end

  -- Keeps the current values of team slot (handle, appearance k) in teams `keys`; answers how many teams keep them and
  -- the record kept (nil when none).
  local function store(keys, handle, team, k)
    local record = TL.collect(handle, team)
    if record == nil then
      return 0, nil
    end
    local n = call(C.PUT, table.concat(keys, ","), handle, record, k or 1)
    return type(n) == "number" and n or 0, record
  end

  local function handles(text)
    local list = {}
    for _, w in ipairs(split(text)) do
      list[#list + 1] = handle_of(w)
    end
    return list
  end

  -- The worn state: the team whose builds its members wear (key, set, members) and, while it is a shown team, the
  -- active team whose other players still wear its builds (base = { key, members }).
  local function state()
    local usable, seeded, key, set, members, base_key, base_members = call(C.STATE)
    if usable ~= true then
      return nil
    end
    local base = nil
    if type(base_key) == "string" and base_key ~= "" then
      base = { key = base_key, members = handles(base_members) }
    end
    return { seeded = seeded == true, key = key ~= "" and key or nil, set = set, members = handles(members), base = base }
  end

  local function contains(list, handle)
    for _, h in ipairs(list or {}) do
      if h == handle then
        return true
      end
    end
    return false
  end

  --- Advanced: The team slots of member list `list` ({ charaStHdl }, a card once per appearance), in order:
  --- { { handle, appearance } }; appearance k = the k-th time that card stands in the list.
  function TL.team_slots(list)
    local seen, out = {}, {}
    for _, h in ipairs(list or {}) do
      seen[h] = (seen[h] or 0) + 1
      out[#out + 1] = { handle = h, appearance = seen[h] }
    end
    return out
  end

  -- The team slots of `list` the game plays now: it holds one record per card, so only a card's first appearance is
  -- kept and written; the later ones keep their records untouched until they get shadow records (phase 4 of
  -- docs/plans/player-builds-v2.md).
  local function played_slots(list)
    local out = {}
    for _, s in ipairs(TL.team_slots(list)) do
      if s.appearance == 1 then out[#out + 1] = s end
    end
    return out
  end

  -- True when member list `list` holds card `handle` at least `k` times (team slot (handle, k) is in it).
  local function holds(list, handle, k)
    local n = 0
    for _, h in ipairs(list or {}) do
      if h == handle then n = n + 1 end
    end
    return n >= (k or 1)
  end

  -- Every team of the save with its members: the source's list, else the active team only.
  local function all_teams(key, set)
    if TL.source ~= nil and TL.source.teams ~= nil then
      local ok, list = pcall(TL.source.teams)
      if ok and type(list) == "table" then
        return list
      end
      log("team source: the team list failed:", tostring(list))
    end
    return { { key = key, handles = TL.members(set) or {} } }
  end

  local function hex_list(list)
    local out = {}
    for _, h in ipairs(list) do
      out[#out + 1] = hex(h)
    end
    return table.concat(out, ",")
  end

  -- The first run on a save: every player's current values become his record in every team he is in.
  local function seed(key, set, members)
    local teams_of, order = {}, {}
    for _, t in ipairs(all_teams(key, set)) do
      for _, s in ipairs(played_slots(t.handles)) do
        local id = hex(s.handle) .. "#" .. s.appearance
        if teams_of[id] == nil then
          teams_of[id] = { slot = s, keys = {} }
          order[#order + 1] = id
        end
        table.insert(teams_of[id].keys, t.key)
      end
    end
    local records = 0
    for _, id in ipairs(order) do
      local e = teams_of[id]
      records = records + store(e.keys, e.slot.handle, { key = e.keys[1] }, e.slot.appearance)
    end
    call(C.ACTIVATE, key, set, hex_list(members), true)
    log("first run: the current values of", #order, "player(s) kept as", records, "team record(s); active team", key)
  end

  -- A team slot (handle, appearance k) that enters the active team: the record it plays there (its dock build, or the
  -- extra build it names), else the defaults of a first time in it.
  -- `known` = the record he wears now (its equal fields are not written again). Answers "record" / "default" and true
  -- when a field was blocked.
  local function enter(handle, team, k, known)
    local record = call(C.GET, team.key, handle, k or 1)
    if type(record) == "string" and record ~= "" then
      return "record", TL.apply(OWN_SIDE, handle, record, team, true, known)
    end
    return "default", TL.apply(OWN_SIDE, handle, nil, team, true)
  end

  -- The team slots each card plays wears now: { [handle] = { key, set, appearance } } from worn state `st` (the worn
  -- team's members, then the active team's other players while a team is shown), and the order they were met in.
  local function worn_by(st)
    local wear, order = {}, {}
    local function add(list, key, set)
      for _, s in ipairs(played_slots(list)) do
        if wear[s.handle] == nil then
          wear[s.handle] = { key = key, set = set, appearance = s.appearance }
          order[#order + 1] = s.handle
        end
      end
    end
    if st.key ~= nil then add(st.members, st.key, st.set) end
    if st.base ~= nil then add(st.base.members, st.base.key, nil) end
    return wear, order
  end

  -- The team key card `handle` wears the build of now (team slot appearance 1); nil when none.
  local function wears(st, handle)
    if st == nil then
      return nil
    end
    local w = worn_by(st)[handle]
    return w ~= nil and w.key or nil
  end

  -- The active set holds no team (a story party, a mode's own party): the teams worn last keep their players' values,
  -- they leave them (each field's leave), and no team is active until a team set is again.
  local function release(why)
    local st = state()
    if st == nil or not st.seeded or st.key == nil then
      return false
    end
    local wear, order = worn_by(st)
    local kept = 0
    field_hooks("begin")
    for _, h in ipairs(order) do
      local w = wear[h]
      kept = kept + (store({ w.key }, h, w, w.appearance) > 0 and 1 or 0)
    end
    for _, h in ipairs(order) do
      leave(h, wear[h])
    end
    field_hooks("finish")
    call(C.RELEASE)
    log(tostring(why) .. ":", "the active set holds no team: team", st.key, "released, kept", kept, "left", #order)
    return true
  end

  --- Advanced: Makes the players carry the values of the team they wear (TL.playing_set: the team the lineup shows, else
  --- the active one): the players of the team they wore keep theirs in it first. An active set that holds no team
  --- releases the team active last (its players leave it). `why` names the trigger in the log. Off online and on a slot
  --- a mode reserved.
  function TL.sync(why)
    if type(VRFW.team_dock) == "table" and VRFW.team_dock.online() then
      return false
    end
    local set = TL.playing_set()
    local key = TL.team_key(set)
    if key == nil then
      if set ~= nil then
        release(why)
      end
      return false
    end
    local st = state()
    if st == nil then
      return false
    end
    local now = TL.members(set)
    if now == nil then
      return false
    end
    if not st.seeded then
      seed(key, set, now)
    end
    if TL.source ~= nil and TL.source.migrate ~= nil then
      local ok, e = pcall(TL.source.migrate)
      if not ok then
        log("team source: the migration failed:", tostring(e))
      end
    end
    if not st.seeded then
      return true
    end
    -- What each card wears now and what he must wear: a member of the team the players wear (the shown one, else the
    -- active one) wears its build; while a team is shown, the active team's other players keep wearing theirs (carried);
    -- anyone else wears none. Only a card whose worn team changes is written: the team he wore keeps his values first
    -- (all cards before any write, so a part one frees is free for the next), then he leaves it or enters the new one.
    -- Each team slot the game plays is kept and written by its own appearance (played_slots).
    local wear, worn_order = worn_by(st)
    local target, order = {}, {}
    for _, s in ipairs(played_slots(now)) do
      target[s.handle] = { key = key, set = set, appearance = s.appearance }
      order[#order + 1] = s.handle
    end
    local carried = {}
    local active_set = TL.active_set()
    local active_key = active_set ~= nil and active_set ~= set and TL.team_key(active_set) or nil
    if active_key ~= nil and active_key ~= key then
      for _, s in ipairs(played_slots(TL.members(active_set))) do
        if target[s.handle] == nil then
          target[s.handle] = { key = active_key, set = active_set, appearance = s.appearance, carried = true }
          order[#order + 1] = s.handle
          carried[#carried + 1] = s.handle
        end
      end
    end
    for _, h in ipairs(worn_order) do
      if target[h] == nil then order[#order + 1] = h end
    end
    local function same(w, t)
      return w ~= nil and t ~= nil and w.key == t.key and w.appearance == t.appearance
    end
    local changed = {}
    for _, h in ipairs(order) do
      if not same(wear[h], target[h]) then changed[#changed + 1] = h end
    end
    local kept, entered, defaults, gone, blocked = 0, 0, 0, 0, {}
    if #changed > 0 then
      field_hooks("begin")
      local known = {}
      for _, h in ipairs(changed) do
        local w = wear[h]
        if w ~= nil then
          local n, record = store({ w.key }, h, w, w.appearance)
          kept = kept + (n > 0 and 1 or 0)
          known[h] = record
        end
      end
      for _, h in ipairs(changed) do
        if wear[h] ~= nil and target[h] == nil then
          leave(h, wear[h])
          gone = gone + 1
        end
      end
      for _, h in ipairs(changed) do
        local t = target[h]
        if t ~= nil then
          entered = entered + 1
          local how, refused = enter(h, t, t.appearance, known[h])
          if how == "default" then defaults = defaults + 1 end
          if refused then blocked[#blocked + 1] = h end
        end
      end
      -- A part the shown team gives is held by a carried player (an item, a move copy): the carried players keep their
      -- values in the active team and leave it, then the refused cards are written again.
      if #blocked > 0 and #carried > 0 then
        for _, h in ipairs(carried) do
          local t = target[h]
          if same(wear[h], t) then
            kept = kept + (store({ t.key }, h, t, t.appearance) > 0 and 1 or 0)
          end
        end
        for _, h in ipairs(carried) do
          leave(h, target[h])
          target[h] = nil
          gone = gone + 1
        end
        for _, h in ipairs(blocked) do
          enter(h, target[h], target[h].appearance)
        end
        log(tostring(why) .. ":", #blocked, "card(s) refused a part a carried player held: the", #carried,
          "carried player(s) left team", active_key)
        carried = {}
      end
      field_hooks("finish")
    end
    local list = hex_list(now)
    local base_key, base_list = "", ""
    if #carried > 0 then
      base_key, base_list = active_key, hex_list(carried)
    end
    local was_base = st.base ~= nil and st.base.key or ""
    local was_list = st.base ~= nil and hex_list(st.base.members) or ""
    if st.key ~= key or st.set ~= set or list ~= hex_list(st.members) or base_key ~= was_base or base_list ~= was_list then
      call(C.ACTIVATE, key, set, list, false, base_key, base_list)
    end
    if #changed > 0 then
      log(tostring(why) .. ":", "team", tostring(st.key), "->", key, "changed", #changed, "kept", kept, "written", entered,
        "defaults", defaults, "left", gone, "carried", #carried)
    end
    return true
  end

  -- A member placed into a team set by the game's placement command (a swap of the formation screen, the bank's move to
  -- the team): the active team's players carry that team's values at once, before anyone is edited, so a value set
  -- after the swap is never replaced by an older record at the next sync. It runs at the frame after the placement, once
  -- the whole swap is done, and only where this menu reads the active team as the stored state does (a field registered
  -- and the same team key); elsewhere the next sync of a menu that does catches it.
  local placed = false
  local function sync_placed()
    if next(TL.fields) == nil then
      return
    end
    local key, st = TL.team_key(TL.playing_set()), state()
    if key == nil or st == nil or not st.seeded or st.key ~= key then
      return
    end
    TL.sync("member placed")
  end
  if VRFW.host ~= nil and VRFW.commands.TEAM_PLACE ~= nil then
    -- The command hook goes in at the first frame, because 85_command_hooks.lua defines hook_command after this file loads.
    local hooked = false
    -- frame-calls: hooks TEAM_PLACE at the first frame, then syncs only at the frame after a placement (placed)
    VRFW.host.wrap("PostStep", function(orig)
      return function(...)
        local r = table.pack(orig(...))
        if not hooked and VRFW.host.hook_command ~= nil then
          hooked = true
          VRFW.host.hook_command(VRFW.commands.TEAM_PLACE, function(nxt, cmd, ...)
            local placed_result = table.pack(nxt(cmd, ...))
            placed = true
            return table.unpack(placed_result, 1, placed_result.n)
          end, "VRFW.team_loadout")
        end
        if placed then
          placed = false
          local ok, e = pcall(sync_placed)
          if not ok then
            log("member placed: sync failed", tostring(e))
          end
        end
        return table.unpack(r, 1, r.n)
      end
    end, { id = "VRFW.team_loadout.member_placed" })
  end

  --- Advanced: Makes the players wear the builds of team set `set` while the lineup screen shows it (nil = the active
  --- team again): the team they wore keeps their values first, so an edit made meanwhile stays in the shown team only.
  --- `why` names the trigger in the log. Off online.
  function TL.show(set, why)
    if type(VRFW.team_dock) == "table" and VRFW.team_dock.online() then
      return false
    end
    local shown = tonumber(call(C.SHOWN))
    local want = (type(set) == "number" and set >= 0) and set or -1
    if shown ~= want then
      call(C.SHOW, want)
    end
    return TL.sync(why)
  end

  --- Advanced: Makes team set `set` the team set in use while a team list shows it (nil = none: the worn team again):
  --- the roster signal's scripts (the roles its staff slots give, its roster places) follow it; the players keep wearing
  --- their builds. A lineup's shown team wins over it. Off online.
  function TL.view(set)
    if type(VRFW.team_dock) == "table" and VRFW.team_dock.online() then
      return false
    end
    return call(C.VIEW, (type(set) == "number" and set >= 0) and set or -1) == true
  end

  --- Advanced: True when player `handle` plays in the team whose builds the players wear (TL.playing_set; a seeded save,
  --- not online).
  function TL.is_active_member(handle)
    if type(VRFW.team_dock) == "table" and VRFW.team_dock.online() then
      return false
    end
    local st = state()
    local members = st ~= nil and st.seeded and TL.members(TL.playing_set()) or nil
    return members ~= nil and contains(members, handle)
  end

  --- Advanced: True when team slot (player `handle`, appearance `k`, 1 when nil) has a record of its own in the team of
  --- team set `set` (the team whose builds the players wear when nil).
  function TL.has_record(handle, set, k)
    local key = TL.team_key(set or TL.playing_set())
    if key == nil or state() == nil then
      return false
    end
    local record = call(C.GET, key, handle, k or 1)
    return type(record) == "string" and record ~= ""
  end

  --- Advanced: Copies the current values of player `handle` to every other team he is in; answers how many teams got them.
  function TL.copy_to_all(handle)
    local set = TL.playing_set()
    local key = TL.team_key(set)
    if key == nil or state() == nil then
      return 0
    end
    local keys = {}
    for _, t in ipairs(all_teams(key, set)) do
      if t.key ~= key and contains(t.handles, handle) then
        keys[#keys + 1] = t.key
      end
    end
    if #keys == 0 then
      return 0
    end
    local n = store(keys, handle, { key = key, set = set })
    log("copy of", hex(handle), "from", key, "to", n, "team(s)")
    return n
  end

  --- Advanced: Puts player `handle` back on the defaults of a first time in the team he wears (TL.playing_set) and drops
  --- his record there (team slot appearance 1).
  function TL.reset(handle)
    local set = TL.playing_set()
    local key = TL.team_key(set)
    if key == nil or state() == nil then
      return false
    end
    local team = { key = key, set = set }
    TL.apply(OWN_SIDE, handle, nil, team, true)
    call(C.DROP, key, handle, 1)
    log("defaults written for", hex(handle), "in", key)
    return true
  end

  --- Advanced: Puts record text `record` ("<field key>=<value>" lines) under team `key` for team slot (player `handle`,
  --- appearance `k`, 1 when nil); with `replace` false a record it already has there stays.
  function TL.keep(key, handle, record, replace, k)
    if type(key) ~= "string" or type(record) ~= "string" or record == "" or state() == nil then
      return false
    end
    if not replace then
      local now = call(C.GET, key, handle, k or 1)
      if type(now) == "string" and now ~= "" then
        return false
      end
    end
    local n = call(C.PUT, key, handle, record, k or 1)
    return type(n) == "number" and n > 0
  end

  --- Advanced: The extra build slot team slot (player `handle`, appearance `k`) plays in team `key` ("" or nil = the
  --- active team); nil when it plays its dock build.
  function TL.build_ref(key, handle, k)
    local slot = tonumber(call(C.REF_GET, key or "", handle, k or 1))
    return (slot ~= nil and slot >= 0) and slot or nil
  end

  --- Advanced: Makes team slot (player `handle`, appearance `k`) of the team the players wear (TL.playing_set) play extra
  --- build `slot` of his card (nil = his dock build again): his current values are kept first (in the build he played),
  --- then the new build is written on him. Answers true when kept.
  function TL.use_build(handle, k, slot)
    local set = TL.playing_set()
    local key = TL.team_key(set)
    if key == nil or state() == nil then
      return false
    end
    local team = { key = key, set = set }
    k = k or 1
    local live = k == 1 and holds(TL.members(set), handle, k)   -- the game plays a card's first appearance only
    if live then store({ key }, handle, team, k) end
    if call(C.REF_PUT, key, handle, k, slot or -1) ~= true then
      return false
    end
    if live then enter(handle, team, k) end
    log("team slot", hex(handle), k, "in", key, "plays", slot ~= nil and ("extra build " .. slot) or "its dock build")
    return true
  end

  --- Advanced: Makes an extra build of player `handle`'s card: kind `kind` ("miximax" / "change"), partner card handle
  --- `partner`, build field text `text` and `match` (docs/framework/build-store.md). One build per (kind, partner).
  --- Answers its slot and "made" / "exists", or nil and why.
  function TL.extra_create(handle, kind, partner, text, match)
    local slot, how = call(C.EXTRA_CREATE, handle, kind, partner or 0, text, match or "")
    slot = tonumber(slot)
    if slot == nil or slot < 0 then
      return nil, how
    end
    return slot, how
  end

  --- Advanced: The slot of the extra build of player `handle` of kind `kind` with partner card handle `partner`; nil when none.
  function TL.extra_find(handle, kind, partner)
    local slot = tonumber(call(C.EXTRA_FIND, handle, kind, partner or 0))
    return (slot ~= nil and slot >= 0) and slot or nil
  end

  --- Advanced: Deletes extra build `slot` of player `handle`'s card; every team slot that played it goes back to its dock
  --- build (written on him at once when he plays it in the active team). Answers true and how many team slots fell back.
  function TL.extra_delete(handle, slot)
    local set = TL.playing_set()
    local key = TL.team_key(set)
    local team = key ~= nil and { key = key, set = set } or nil
    local playing = {}
    if team ~= nil then
      for _, s in ipairs(played_slots(TL.members(set))) do
        if s.handle == handle and TL.build_ref(key, handle, s.appearance) == slot then
          playing[#playing + 1] = s.appearance
          store({ key }, handle, team, s.appearance)
        end
      end
    end
    local deleted, fell_back = call(C.EXTRA_DELETE, handle, slot)
    if deleted ~= true then
      return false, 0
    end
    for _, k in ipairs(playing) do enter(handle, team, k) end
    return true, tonumber(fell_back) or 0
  end

  --- Advanced: The extra builds of player `handle`'s card from the lowest slot: { { slot, kind, partner = card id,
  --- partner_handle, name } } (partner_handle nil when the partner is not in the bank, name nil = the automatic name).
  function TL.extra_builds(handle)
    local text = call(C.EXTRA_LIST, handle)
    local out = {}
    for line in tostring(text or ""):gmatch("[^\n]+") do
      local slot, kind, partner, partner_hex, name = line:match("^(%d+)\t([^\t]*)\t([^\t]*)\t(%x*)\t(.*)$")
      if slot ~= nil then
        out[#out + 1] = { slot = tonumber(slot), kind = kind, partner = partner ~= "" and partner or nil,
          partner_handle = partner_hex ~= "" and handle_of(partner_hex) or nil, name = name ~= "" and name or nil }
      end
    end
    return out
  end

  --- Advanced: Names extra build `slot` of player `handle`'s card (`name` "" or nil = its automatic name). True when kept.
  function TL.rename_build(handle, slot, name)
    return call(C.RENAME, handle, slot, name or "") == true
  end

  --- Advanced: The records of the players of team set `set`, { [charaStHdl] = record } (team slot appearance 1 of each
  --- card): the current values of a player who wears that team's build now, the kept records for the others.
  function TL.records_of(set)
    local out = {}
    TL.playing_set() -- forgets a shown team whose lineup is gone
    local key, members, st = TL.team_key(set), TL.members(set), state()
    if key == nil or members == nil or st == nil then
      return out
    end
    local wear = worn_by(st)
    for _, h in ipairs(members) do
      local live = wear[h] ~= nil and wear[h].key == key
      local record = live and TL.collect(h, { key = key, set = set }) or call(C.GET, key, h)
      if type(record) == "string" and record ~= "" then
        out[h] = record
      end
    end
    return out
  end

  --- Advanced: `records` ({ [charaStHdl] = record }) as one text for a command: "<hex>\31<record>" joined by "\30".
  function TL.pack(records)
    local parts = {}
    for h, record in pairs(records) do
      parts[#parts + 1] = hex(h) .. "\31" .. record
    end
    table.sort(parts)
    return table.concat(parts, "\30")
  end

  --- Advanced: The records of a TL.pack text.
  function TL.unpack(text)
    local out = {}
    for entry in tostring(text or ""):gmatch("[^\30]+") do
      local h, record = entry:match("^(%x+)\31(.*)$")
      if h ~= nil and record ~= "" then
        out[handle_of(h)] = record
      end
    end
    return out
  end

  --- Internal: Drops every record of team `key` (a team that was replaced by a new one).
  function TL.forget(key)
    if type(key) ~= "string" then
      return 0
    end
    local n = call(C.DROP, key, 0)
    return type(n) == "number" and n or 0
  end

  -- The source's optional function `name` called with `...`; nil when there is none or it fails.
  local function source_call(name, ...)
    local f = TL.source ~= nil and TL.source[name] or nil
    if f == nil then
      return nil
    end
    local ok, value = pcall(f, ...)
    if not ok then
      log("team source:", name, "failed:", tostring(value))
      return nil
    end
    return value
  end

  --- Advanced: The team name of dock `number` (the source's), nil when the source names none.
  function TL.dock_name(number)
    local name = source_call("name", number)
    return type(name) == "string" and name ~= "" and name or nil
  end

  --- Advanced: The crest (emblem id) of dock `number` (the source's `emblem`), nil when it has none.
  function TL.dock_emblem(number)
    local emblem = tonumber(source_call("emblem", number))
    return emblem ~= nil and emblem ~= 0 and emblem or nil
  end

  --- Advanced: The dock slots of player `handle`, slot N = dock N (docs/framework/team-loadout.md section 6c):
  --- { capacity = how many docks, active = the dock whose builds the players wear (TL.playing_set) or nil, slots = {
  --- { number, appearance, key, value, build } } } from the lowest dock, one per appearance of him in each dock; value =
  --- the value of field `field` in the record that team slot plays (his current one in the team he wears), nil when it
  --- has none there; build = the
  --- extra build slot it plays (nil = its dock build). nil when no team is usable.
  function TL.dock_slots(handle, field)
    if state() == nil or VRFW.dock_slots == nil then
      return nil
    end
    local set = TL.playing_set()
    local key = TL.team_key(set)
    local teams = all_teams(key, set)
    if TL.source == nil or TL.source.teams == nil then
      teams[1].number = type(set) == "number" and set + 1 or nil   -- the active team set is the only dock known
    end
    local out = { slots = {}, capacity = tonumber(source_call("capacity")) or 0 }
    for _, team in ipairs(teams) do
      if team.key == key then
        out.active = tonumber(team.number)
      end
    end
    local worn = wears(state(), handle)
    for _, slot in ipairs(VRFW.dock_slots.of_player(teams, handle)) do
      -- the game holds one record per card: the first appearance in the team whose build he wears carries his current
      -- values (the shown team, or the active one he is carried in meanwhile)
      local live = slot.key == worn and slot.appearance == 1
      local record = live and TL.collect(handle, { key = slot.key }) or call(C.GET, slot.key, handle, slot.appearance)
      local value = parse(record)[field]
      slot.value = value ~= "" and value or nil
      slot.build = TL.build_ref(slot.key, handle, slot.appearance)
      out.slots[#out.slots + 1] = slot
      out.capacity = math.max(out.capacity, slot.number)
    end
    out.capacity = math.max(out.capacity, out.active or 0)
    return out
  end

  --- Advanced: Teams of the source that are gone (a deleted or replaced dock: its key starts with the source's prefix and
  --- no dock has it now) leave the value of field `field` of each of their team slots in the card's saved builds (once
  --- per text; `no_build` = a value of the field that is no build, left out), then their records go. Answers how many
  --- values went into the libraries and how many teams went.
  function TL.keep_gone_teams(field, no_build)
    if state() == nil or type(field) ~= "string" then
      return 0, 0
    end
    local prefix, teams = source_call("prefix"), source_call("teams")
    if type(prefix) ~= "string" or prefix == "" or type(teams) ~= "table" or #teams == 0 then
      return 0, 0                          -- without the whole team list nothing can be called gone
    end
    local keys = {}
    for _, team in ipairs(teams) do
      keys[#keys + 1] = team.key
    end
    local kept, gone = call(C.KEEP_GONE, table.concat(keys, ","), prefix, field, no_build)
    kept, gone = tonumber(kept) or 0, tonumber(gone) or 0
    if gone > 0 then
      log("gone teams:", gone, "dropped,", kept, "value(s) of", field, "kept in the build libraries")
    end
    return kept, gone
  end

  -- Runs the registrations of the lua_early mods' `_all` files, which load before this file.
  local queue = rawget(VRFW, "team_loadout_queue")
  rawset(VRFW, "team_loadout_queue", nil)
  if type(queue) == "table" then
    for _, register in ipairs(queue) do
      local ok, err = pcall(register, TL)
      if not ok then
        log("queued registration failed:", tostring(err))
      end
    end
  end

  -- A bank page that is mounted, or given back, may hold another active team.
  local function wire(TD)
    TD.on("page_changed", "VRFW.team_loadout", function()
      TL.sync("team page")
    end)
    TD.on("saved_page_changed", "VRFW.team_loadout", function()
      TL.sync("lent team page")
    end)
  end
  if type(VRFW.team_dock) == "table" then
    wire(VRFW.team_dock)
  else
    VRFW.team_dock_queue = VRFW.team_dock_queue or {}
    table.insert(VRFW.team_dock_queue, wire)
  end
end
