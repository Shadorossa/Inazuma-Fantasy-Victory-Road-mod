-- Internal:
-- lua_patch.scope: lazy
-- Team loadouts: each team keeps what its players carry; the team made active gets its own values back (docs/framework/team-loadout.md).
-- The registry of the fields and of the team source, the worn team and the switch hooks are VRFW.team_loadout_setup
-- (018_team_loadout_setup.lua, every menu); this library loads on a menu's first use of VRFW.team_loadout.
if VRFW.team_loadout == nil then
  local R = VRFW.team_loadout_setup
  local TL = {}
  --- Advanced: The team loadout service.
  VRFW.team_loadout = TL

  local C = {
    ACTIVATE = VRFW.commands.VRFW_TEAM_LOADOUT_ACTIVATE,
    GET = VRFW.commands.VRFW_TEAM_LOADOUT_GET,
    PUT = VRFW.commands.VRFW_TEAM_LOADOUT_PUT,
    PUT_RECORDS = VRFW.commands.VRFW_TEAM_LOADOUT_PUT_RECORDS,
    DROP = VRFW.commands.VRFW_TEAM_LOADOUT_DROP,
    RELEASE = VRFW.commands.VRFW_TEAM_LOADOUT_RELEASE,
    SHOW = VRFW.commands.VRFW_TEAM_LOADOUT_SHOW,
    SHOWN = VRFW.commands.VRFW_TEAM_LOADOUT_SHOWN,
    VIEW = VRFW.commands.VRFW_TEAM_LOADOUT_VIEW,
    KEEP_GONE = VRFW.commands.VRFW_TEAM_LOADOUT_KEEP_GONE,
    REF_GET = VRFW.commands.VRFW_PLAYER_BUILD_REF_GET,
    REF_PUT = VRFW.commands.VRFW_PLAYER_BUILD_REF_PUT,
    REF_ORDER = VRFW.commands.VRFW_PLAYER_BUILD_REF_ORDER,
    EXTRA_CREATE = VRFW.commands.VRFW_PLAYER_BUILD_EXTRA_CREATE,
    EXTRA_DELETE = VRFW.commands.VRFW_PLAYER_BUILD_EXTRA_DELETE,
    EXTRA_KEEP = VRFW.commands.VRFW_PLAYER_BUILD_EXTRA_KEEP,
    EXTRA_FIND = VRFW.commands.VRFW_PLAYER_BUILD_EXTRA_FIND,
    EXTRA_LIST = VRFW.commands.VRFW_PLAYER_BUILD_EXTRA_LIST,
    RENAME = VRFW.commands.VRFW_PLAYER_BUILD_RENAME,
    SET_CREATE = VRFW.commands.VRFW_PLAYER_SET_CREATE,
    SET_DELETE = VRFW.commands.VRFW_PLAYER_SET_DELETE,
    SET_LIST = VRFW.commands.VRFW_PLAYER_SET_LIST,
    SET_PLACING = VRFW.commands.VRFW_PLAYER_SET_PLACING,
    SET_WEAR = VRFW.commands.VRFW_PLAYER_SET_WEAR,
    SET_WORN = VRFW.commands.VRFW_PLAYER_SET_WORN,
    SHADOW_LIST = VRFW.commands.VRFW_SHADOW_LIST,
    SHADOW_MAKE = VRFW.commands.VRFW_SHADOW_MAKE,
    SHADOW_DROP = VRFW.commands.VRFW_SHADOW_DROP,
    BUILD_FIELD = VRFW.commands.VRFW_PLAYER_BUILD_FIELD,
    BUILD_GET = VRFW.commands.VRFW_PLAYER_BUILD_GET,
    BUILD_PUT = VRFW.commands.VRFW_PLAYER_BUILD_PUT,
    TEXT_GET = VRFW.commands.TEXT_GET,
    CHARA_STATUS = VRFW.commands.CHARA_STATUS,
    CHARA_NAME = VRFW.commands.CHARA_NAME,
  }
  local OWN_SIDE = 0 -- the side a team switch writes: the player's own team
  --- Advanced: A field's apply answer: a part was refused because another player holds it (an item, a move copy).
  TL.BLOCKED = "blocked"

  local log = R.log
  --- Advanced: Log function of the team loadout.
  TL.log = log

  local call = R.call

  local function hex(handle)
    return string.format("%08X", VRFW.ids.unsigned_or(handle, 0))
  end

  local handle_of = R.handle_of

  local function field_keys()
    local keys = {}
    for k in pairs(R.fields) do
      keys[#keys + 1] = k
    end
    table.sort(keys)
    return keys
  end

  --- Advanced: The stable key of the team in team set `set`; nil when that set holds no team.
  TL.team_key = R.team_key

  --- Advanced: The member handles of team `team` (the playing team when nil) of team set `set`; nil when unreadable.
  TL.members = R.members

  --- Advanced: The team set of the active team; nil when the game does not answer.
  TL.active_set = R.active_set

  --- Advanced: The team set whose builds the players wear: the team the lineup screen shows while it is up (a dock that
  --- is not the active one), else the active team; nil when the game does not answer. A shown team whose lineup is gone
  --- is forgotten here.
  TL.playing_set = R.playing_set

  --- Internal: Every registered field's value of player `handle` as one record text ("<key>=<value>" lines); nil when none.
  function TL.collect(handle, team)
    local member, lines = { handle = handle }, {}
    for _, key in ipairs(field_keys()) do
      local ok, v = pcall(R.fields[key].collect, member, team)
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

  -- Field `key`'s values of players `handles` in team `team`, { [handle] = value }: its collect_many once when it has
  -- one, else its collect per player.
  local function field_values(key, handles, team)
    local f, values = R.fields[key], {}
    if f.collect_many ~= nil then
      local members = {}
      for i, h in ipairs(handles) do
        members[i] = { handle = h }
      end
      local ok, many = pcall(f.collect_many, members, team)
      if ok and type(many) == "table" then
        return many
      end
      log("field", key, "collect_many failed:", tostring(many))
      return values
    end
    for _, h in ipairs(handles) do
      local ok, v = pcall(f.collect, { handle = h }, team)
      if not ok then
        log("field", key, "collect failed for", hex(h), tostring(v))
      else
        values[h] = v
      end
    end
    return values
  end

  --- Internal: The records of players `handles` (TL.collect of each), { [handle] = record }; a field with collect_many
  --- reads them all in one call.
  function TL.collect_all(handles, team)
    local lines = {}
    for _, key in ipairs(field_keys()) do
      local values = field_values(key, handles, team)
      for _, h in ipairs(handles) do
        local v = values[h]
        if v ~= nil then
          local text = tostring(v)
          if text:find("\n", 1, true) then
            log("field", key, "value of", hex(h), "has a line break: left out")
          else
            lines[h] = lines[h] or {}
            lines[h][#lines[h] + 1] = key .. "=" .. text
          end
        end
      end
    end
    local out = {}
    for h, list in pairs(lines) do
      out[h] = table.concat(list, "\n")
    end
    return out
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
  --- written, unless it is unfinished (a part of it could not be written before). Answers true when a field was blocked
  --- (TL.BLOCKED), and the values to keep in place of the record's ({ [field key] = value }, nil when none).
  function TL.apply(side, handle, record, team, fill, known)
    local member, values, worn = { handle = handle }, parse(record), parse(known)
    local blocked, changed = false, nil
    for _, key in ipairs(field_keys()) do
      local f, v = R.fields[key], values[key]
      local ok, e, keep = true, nil, nil
      if v ~= nil then
        if v ~= worn[key] or (f.unfinished ~= nil and f.unfinished(v)) then
          ok, e, keep = pcall(f.apply, side, member, v, team)
          blocked = blocked or (ok and e == TL.BLOCKED)
        end
      elseif fill and f.default ~= nil then
        ok, e, keep = pcall(f.default, member, team)
      end
      if not ok then
        log("field", key, "write failed for", hex(handle), tostring(e))
      elseif type(keep) == "string" and keep ~= v then
        changed = changed or {}
        changed[key] = keep
      end
    end
    return blocked, changed
  end

  -- Record text `record` with the lines of fields `changed` ({ [field key] = value }) in place of its own.
  local function with_values(record, changed)
    local values, keys, lines = parse(record), {}, {}
    for key, value in pairs(changed) do values[key] = value end
    for key in pairs(values) do keys[#keys + 1] = key end
    table.sort(keys)
    for i, key in ipairs(keys) do lines[i] = key .. "=" .. values[key] end
    return table.concat(lines, "\n")
  end

  -- Each field's optional `name` hook (begin / finish of a switch).
  local function field_hooks(name)
    for _, key in ipairs(field_keys()) do
      local f = R.fields[key][name]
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
      local f = R.fields[key]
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
    local st = R.state()
    if st ~= nil and st.bare[handle] then return 0, nil end
    local record = TL.collect(handle, team)
    if record == nil then
      return 0, nil
    end
    local n = call(C.PUT, table.concat(keys, ","), handle, record, k or 1)
    return type(n) == "number" and n or 0, record
  end

  local state = R.state

  local function contains(list, handle)
    for _, h in ipairs(list or {}) do
      if h == handle then
        return true
      end
    end
    return false
  end

  -- The live shadow records as { [shadow handle] = the bank card it copies } (docs/framework/shadow-records.md).
  local function shadow_cards()
    local out = {}
    for shadow, card in tostring(call(C.SHADOW_LIST) or ""):gmatch("(%x+):(%x+)") do out[handle_of(shadow)] = handle_of(card) end
    return out
  end

  -- The bank card member handle `h` stands for: a shadow record's card, else `h` (`cards` = shadow_cards()).
  local function card_of(h, cards)
    return (cards or shadow_cards())[h] or h
  end

  --- Advanced: The team slots of member list `list` ({ charaStHdl }, a card once per appearance), in order:
  --- { { handle, card, appearance } }; `card` = the bank card the member is (a shadow record's card), appearance k = the
  --- k-th time that card stands in the list; `handle` = the member handle that plays it.
  function TL.team_slots(list)
    local seen, out, cards = {}, {}, shadow_cards()
    for _, h in ipairs(list or {}) do
      local card = card_of(h, cards)
      seen[card] = (seen[card] or 0) + 1
      out[#out + 1] = { handle = h, card = card, appearance = seen[card] }
    end
    return out
  end

  -- The team slots of `list` the game plays now: each member handle once (a card's later appearances play under shadow
  -- records of their own, docs/framework/shadow-records.md); a handle the list repeats plays its first place only.
  local function played_slots(list)
    local out, seen = {}, {}
    for _, s in ipairs(TL.team_slots(list)) do
      if not seen[s.handle] then
        seen[s.handle] = true
        out[#out + 1] = s
      end
    end
    return out
  end

  -- The member handle that plays team slot (card `handle`, appearance `k`) in member list `list`; nil when it is not in it.
  local function slot_handle(list, handle, k)
    for _, s in ipairs(played_slots(list)) do
      if s.card == handle and s.appearance == (k or 1) then return s.handle end
    end
    return nil
  end

  -- Every team of the save with its members: the source's list, else the active team only.
  local function all_teams(key, set)
    if R.source ~= nil and R.source.teams ~= nil then
      local ok, list = pcall(R.source.teams)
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

  -- The builds cards wear while a screen shows or edits them (TL.set_wear): { [charaStHdl] = { slot, field = the build
  -- field's key, match = the build's, before = the build field value he wears again when the wear ends, value = the
  -- build's value as written on him } }.
  local wearing = {}

  -- A team slot (handle, appearance k) that enters the active team: the record it plays there (its dock build, or the
  -- extra build it names), else the defaults of a first time in it.
  -- `known` = the record he wears now (its equal fields are not written again). Answers "record" / "default" and true
  -- when a field was blocked. What a field answers to keep instead (parts it could not write, a default that keeps what
  -- he wears) goes into the record.
  local function enter(handle, team, k, known)
    local record = call(C.GET, team.key, handle, k or 1)
    local stored = type(record) == "string" and record ~= ""
    local blocked, changed = TL.apply(OWN_SIDE, handle, stored and record or nil, team, true, known)
    if changed ~= nil then call(C.PUT, team.key, handle, with_values(stored and record or "", changed), k or 1) end
    -- a screen dresses him in a build meanwhile (a set card just placed): what he wears from now is his team slot's, no
    -- edit of that build, and the end of that wear leaves it on him
    local w = wearing[handle]
    if w ~= nil then
      -- the build of the slot itself: a read of him now would carry the parts that wait in the build the screen shows
      w.before = (changed ~= nil and changed[w.field]) or (stored and parse(record)[w.field]) or ""
      w.value = parse(TL.collect(handle))[w.field] or w.value
    end
    return stored and "record" or "default", blocked
  end

  -- The team slots each card plays wears now: { [handle] = { key, set, appearance } } from worn state `st` (the worn
  -- team's members, then the active team's other players while a team is shown), and the order they were met in. A bare
  -- shadow record (st.bare) wears nothing: his empty record is never kept as his build, and he is written again. A copy
  -- whose appearance number changed since (R.moved) answers its new one; `kept` = he left, and his values are kept already.
  local function worn_by(st)
    local wear, order = {}, {}
    local function add(list, key, set)
      for _, s in ipairs(played_slots(list)) do
        if wear[s.handle] == nil and not st.bare[s.handle] then
          local moved = key == st.key and R.moved[s.handle] or {}
          wear[s.handle] = { key = key, set = set, appearance = moved.appearance or s.appearance, kept = moved.kept }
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

  -- The copies of a repeated card take their builds along when their appearance numbers change (one of them left, another
  -- stands before him now), before anything is kept or named under the new numbers (owner 2026-12-30: each copy keeps
  -- the set it wore). Only the worn team `key` of set `set` tells who had which number. The copies that left keep their
  -- values first.
  local function follow_copies(st, key, set)
    if st == nil or not st.seeded or st.key ~= key or next(R.fields) == nil then return end
    local held, number, listed = {}, {}, {}
    for _, h in ipairs(st.members) do
      if listed[h] then return end                   -- a load left a shadow unnamed: nobody knows which copy he was
      listed[h] = true
    end
    local wear = worn_by(st)
    for _, s in ipairs(played_slots(st.members)) do
      local k = wear[s.handle] ~= nil and wear[s.handle].appearance or s.appearance
      held[s.card] = held[s.card] or {}
      if not (wear[s.handle] ~= nil and wear[s.handle].kept) then held[s.card][k], number[s.handle] = s.handle, k end
    end
    local order, renumbered, playing = {}, {}, {}
    for _, s in ipairs(played_slots(TL.members(set) or {})) do
      order[s.card] = order[s.card] or {}
      order[s.card][s.appearance] = number[s.handle] or 0
      playing[s.handle] = s
      local had = held[s.card] ~= nil and held[s.card][s.appearance] or nil
      if had ~= nil and had ~= s.handle then renumbered[s.card] = true end
    end
    for card in pairs(renumbered) do
      for k, h in pairs(held[card]) do
        if playing[h] == nil then
          if TL.worn_set(h) == nil then store({ key }, h, { key = key, set = set }, k) end
          R.moved[h] = { kept = true }
        else
          R.moved[h] = { appearance = playing[h].appearance }
        end
      end
      if call(C.REF_ORDER, key, card, table.concat(order[card], ",")) ~= true then
        log("the copies of", hex(card), "in", key, "could not take their builds along")
      end
    end
  end

  --- Advanced: True when player `handle` wears the build of a team in use now (the shown or active team), or one a screen
  --- dresses him in: an item he wears is not free to take.
  function TL.in_use(handle)
    return TL.worn_set(handle) ~= nil or wears(state(), handle) ~= nil
  end

  -- Cards `handles` keep what they wear in the team slot they wear it in (`wear[h]` = { key, set, appearance }): read per
  -- team in one go (a field's collect_many: one call for the team, not one per card; owner log 2026-12-09, a team
  -- switch read and encoded each card on its own). A card a screen dresses in a build now (TL.worn_set) wears that build,
  -- not his team slot's: his record stays as it was kept. Answers how many records were kept and { [handle] = record }.
  local function keep_worn(handles, wear)
    local groups, teams = {}, {}
    for _, h in ipairs(handles) do
      local w = wear[h]
      if w ~= nil and not w.kept and TL.worn_set(h) == nil then
        if groups[w.key] == nil then
          groups[w.key] = { team = w, handles = {} }
          teams[#teams + 1] = w.key
        end
        table.insert(groups[w.key].handles, h)
      end
    end
    local kept, records = 0, {}
    for _, key in ipairs(teams) do
      local group = groups[key]
      local read = TL.collect_all(group.handles, group.team)
      for _, h in ipairs(group.handles) do
        local record = read[h]
        if record ~= nil then
          local n = call(C.PUT, key, h, record, wear[h].appearance or 1)
          kept = kept + ((type(n) == "number" and n > 0) and 1 or 0)
          records[h] = record
        end
      end
    end
    return kept, records
  end

  -- The active set holds no team (a story party, a mode's own party): the teams worn last keep their players' values and
  -- the players go on wearing them, unwritten; no team is active until a team set is again (the store names the team
  -- released, so the next switch knows who wears it and frees a part one of them holds for a card that needs it).
  local function release(why)
    local st = state()
    if st == nil or not st.seeded or st.key == nil then
      return false
    end
    local wear, order = worn_by(st)
    field_hooks("begin")
    local kept = keep_worn(order, wear)
    field_hooks("finish")
    call(C.RELEASE)
    log(tostring(why) .. ":", "the active set holds no team: team", st.key, "released, kept", kept, "untouched", #order)
    return true
  end

  -- The teams whose worn players were checked by undressed_of in this menu.
  local dressed_teams = {}

  -- The cards of `handles` that wear team `key` without ever having been dressed in a value of theirs (a field's
  -- `undressed(member, value)`: a build of an earlier version that took its place in the store while they already wore
  -- the team). Asked once per team and menu.
  local function undressed_of(handles, key)
    local out = {}
    if dressed_teams[key] or #handles == 0 then return out end
    dressed_teams[key] = true
    for _, field in ipairs(field_keys()) do
      local f = R.fields[field]
      local values = f.undressed ~= nil and TL.worn_values(handles, field) or {}
      for _, h in ipairs(handles) do
        if type(values[h]) == "string" and not contains(out, h) then
          local ok, yes = pcall(f.undressed, { handle = h }, values[h])
          if ok and yes == true then out[#out + 1] = h end
        end
      end
    end
    return out
  end

  --- Advanced: Makes the players carry the values of the team they wear (TL.playing_set: the team the lineup shows, else
  --- the active one): the players of the team they wore keep theirs in it first. An active set that holds no team
  --- releases the team active last (its players keep wearing its builds). `why` names the trigger in the log. Off on a
  --- slot a mode reserved; online too it runs on this PC's own players (player sets phase 5).
  function TL.sync(why)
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
    if R.source ~= nil and R.source.migrate ~= nil then
      local ok, e = pcall(R.source.migrate)
      if not ok then
        log("team source: the migration failed:", tostring(e))
      end
    end
    if not st.seeded then
      return true
    end
    -- What each card wears now and what he must wear: a member of the team the players wear (the shown one, else the
    -- active one) wears its build; while a team is shown, the active team's other players keep wearing theirs (carried);
    -- anyone else keeps what he wears, unwritten. Only a card whose worn team changes is written: the team he wore keeps
    -- his values first (all cards before any write), then he enters the new one; a card that plays in no team leaves his
    -- only when he holds a part an entering card needs.
    -- Each team slot the game plays is kept and written by its own appearance (played_slots).
    follow_copies(st, key, set)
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
    -- Back from a party that held no team (the story, a mode's own party): the released team kept its players' values
    -- when it was released, so what the party wrote on them (the story's writes, edits made there) stays in the party
    -- (owner 2026-12-09): they are not kept again and each of them is written again, also back into the same team.
    local released = st.key == nil and st.base ~= nil
    local changed, unchanged = {}, {}
    for _, h in ipairs(order) do
      local list = ((released and wear[h] ~= nil) or not same(wear[h], target[h])) and changed or unchanged
      list[#list + 1] = h
    end
    for _, h in ipairs(undressed_of(unchanged, key)) do changed[#changed + 1] = h end
    local kept, entered, defaults, gone, untouched, blocked = 0, 0, 0, 0, 0, {}
    if #changed > 0 then
      field_hooks("begin")
      local known = {}
      if not released then
        kept, known = keep_worn(changed, wear)
      end
      -- A card that plays in no team now keeps what he wears (his team keeps it above): nothing is written on him.
      local departed = {}
      for _, h in ipairs(changed) do
        if wear[h] ~= nil and target[h] == nil then
          departed[#departed + 1] = h
        end
      end
      untouched = #departed
      for _, h in ipairs(changed) do
        local t = target[h]
        if t ~= nil then
          entered = entered + 1
          local how, refused = enter(h, t, t.appearance, known[h])
          if how == "default" then defaults = defaults + 1 end
          if refused then blocked[#blocked + 1] = h end
        end
      end
      -- The cards of `list` that may wear a part a refused card wants (every one for a field that does not say).
      local function holders(list)
        local out = {}
        for _, h in ipairs(list) do
          for _, field in ipairs(field_keys()) do
            local f = R.fields[field]
            if f.holds == nil or f.holds({ handle = h }) then
              out[#out + 1] = h
              break
            end
          end
        end
        return out
      end
      -- The refused cards of `list` written again; answers the ones still refused.
      local function enter_again(list)
        local refused_again = {}
        for _, h in ipairs(list) do
          local _, refused = enter(h, target[h], target[h].appearance)
          if refused then refused_again[#refused_again + 1] = h end
        end
        return refused_again
      end
      -- A part two cards of the team swap was still on the other one when the first was written: every card has let go
      -- of his old parts now, so the refused ones are written again while that frees another.
      local refused_before = nil
      while entered > 1 and #blocked > 0 and #blocked ~= refused_before do
        refused_before = #blocked
        blocked = enter_again(blocked)
      end
      -- A part the new team gives is held by a departed card (an item the bank has once, a move copy): the departed
      -- cards leave their team (each field's leave frees its parts), then the refused cards are written again.
      local freeing = #blocked > 0 and holders(departed) or {}
      if #freeing > 0 then
        for _, h in ipairs(freeing) do
          leave(h, wear[h])
          gone = gone + 1
        end
        untouched = #departed - #freeing
        local refused_again = enter_again(blocked)
        log(tostring(why) .. ":", #blocked, "card(s) refused a part a departed card held: the", #freeing,
          "departed card(s) left team", tostring(st.key))
        blocked = refused_again
      end
      -- A part the shown team gives is held by a carried player (an item, a move copy): the carried players keep their
      -- values in the active team and leave it, then the refused cards are written again.
      freeing = #blocked > 0 and holders(carried) or {}
      if #freeing > 0 then
        for _, h in ipairs(freeing) do
          local t = target[h]
          if same(wear[h], t) then
            kept = kept + (store({ t.key }, h, t, t.appearance) > 0 and 1 or 0)
          end
        end
        for _, h in ipairs(freeing) do
          leave(h, target[h])
          target[h] = nil
          gone = gone + 1
        end
        enter_again(blocked)
        log(tostring(why) .. ":", #blocked, "card(s) refused a part a carried player held: the", #freeing,
          "carried player(s) left team", active_key)
        local staying = {}
        for _, h in ipairs(carried) do
          if target[h] ~= nil then staying[#staying + 1] = h end
        end
        carried = staying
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
    if next(st.bare) ~= nil or st.key ~= key or st.set ~= set or list ~= hex_list(st.members) or base_key ~= was_base or base_list ~= was_list then
      call(C.ACTIVATE, key, set, list, false, base_key, base_list)
    end
    R.moved = {}
    if #changed > 0 then
      log(tostring(why) .. ":", "team", tostring(st.key), "->", key, "changed", #changed, "kept", kept, "written", entered,
        "defaults", defaults, "left", gone, "untouched", untouched, "carried", #carried)
    end
    return true
  end

  --- Advanced: The next placement of card `handle` into a team (TEAM_PLACE: the bank's «add to team», a swap) makes
  --- that team slot play build `slot` of his card (a set or an extra build); nil forgets it. The scripts' placement
  --- checks read it too (VRFW.placing_set, CMND_VRFW_PLAYER_SET_PLACING).
  function TL.place_set(handle, slot)
    R.place_sets[handle] = slot
    call(C.SET_PLACING, handle, slot or -1)
  end

  -- The appearance of member `handle` in team `team` of team set `set` after the placement (appearances count in member
  -- order, build-store.md §2); nil when he is not in it. Read from the member he is, not from the placement's place
  -- argument: that is the game's member place, which is no index of the member list (until 2026-12-11 the list index
  -- was compared with it, so a card placed from a set card into a team mostly never named its build, player log
  -- 2026-12-10 «could not name build»).
  local function appearance_of(set, team, handle)
    for _, s in ipairs(played_slots(TL.members(set, team) or {})) do
      if s.handle == handle then return s.appearance end
    end
    return nil
  end

  --- Internal: Names the build of each team slot a card placed from a set card plays (VRFW.team_loadout_setup's
  --- set_placements, filled by its placement hook), before the sync writes him.
  function TL.name_placed_sets()
    local playing = TL.playing_set()
    follow_copies(state(), TL.team_key(playing), playing)
    for _, p in ipairs(R.set_placements) do
      local key = TL.team_key(p.set)
      local k = key ~= nil and appearance_of(p.set, p.team, p.handle) or nil
      if key == nil then
        log("team slot of", hex(p.handle), "in team set", tostring(p.set), "could not name build", p.build,
          ": the team set holds no team")
      elseif k == nil then
        log("team slot of", hex(p.handle), "in team set", tostring(p.set), "team", tostring(p.team),
          "could not name build", p.build, ": he is not in its member list after the placement")
      elseif call(C.REF_PUT, key, p.handle, k, p.build) == true then
        log("team slot", hex(p.handle), k, "in", key, "plays build", p.build, "(placed from its set card)")
      else
        log("team slot", hex(p.handle), k, "in", key, "could not name build", p.build, ": the build store refused it")
      end
    end
    R.set_placements = {}
  end

  -- The team set the players can wear for `set`: itself when it holds a team (it has a team key), else -1 (the active
  -- team's builds). A shown set without a key is let go by the first R.playing_set that reads it (TL.sync's own), so
  -- showing one flipped the shown set every frame while a lineup showed it: SHOW, then SHOW -1 in the same sync, the
  -- roster signal twice a frame and the worn kits remade each time (player crash 2026-12-14 on the skill board).
  local function wearable(set)
    return (type(set) == "number" and set >= 0 and TL.team_key(set) ~= nil) and set or -1
  end

  --- Advanced: Makes the players wear the builds of team set `set` while the lineup screen shows it (nil, or a set that
  --- holds no team = the active team again): the team they wore keeps their values first, so an edit made meanwhile
  --- stays in the shown team only. `why` names the trigger in the log.
  function TL.show(set, why)
    -- SHOWN answers the shown set and whether a mode holds it: only the first is a number (tonumber's second argument
    -- would be the base)
    local shown = call(C.SHOWN)
    local want = wearable(set)
    if tonumber(shown) ~= want then
      call(C.SHOW, want)
    end
    return TL.sync(why)
  end

  --- Advanced: Makes the players wear the builds of team set `set`, which a mode plays without making it the active team
  --- and with no lineup screen (a Battle Bay Personal Teams tile): kept until TL.play(nil) or a lineup shows a team, then
  --- the active team's builds again at that switch. `why` names the trigger in the log.
  function TL.play(set, why)
    local shown, held = call(C.SHOWN)
    local want = wearable(set)
    if want == -1 and held ~= true then
      return false
    end
    if tonumber(shown) ~= want or held ~= (want >= 0) then
      call(C.SHOW, want, want >= 0)
    end
    return TL.sync(why)
  end

  --- Advanced: Makes team set `set` the team set in use while a team list shows it (nil = none: the worn team again):
  --- the roster signal's scripts (the roles its staff slots give, its roster places) follow it; the players keep wearing
  --- their builds. A lineup's shown team wins over it.
  function TL.view(set)
    return call(C.VIEW, (type(set) == "number" and set >= 0) and set or -1) == true
  end

  --- Advanced: True when player `handle` plays in the team whose builds the players wear (TL.playing_set; a seeded save).
  function TL.is_active_member(handle)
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

  --- Advanced: Puts every record of `records` ({ [charaStHdl] = record text }, as TL.records_of gives them) under team
  --- `key` (team slot appearance 1 of each card, a record it already has there replaced), the store written once;
  --- answers how many it keeps.
  function TL.keep_all(key, records)
    if type(key) ~= "string" or type(records) ~= "table" or next(records) == nil or state() == nil then
      return 0
    end
    local n = call(C.PUT_RECORDS, key, TL.pack(records))
    return type(n) == "number" and n or 0
  end

  --- Advanced: The build slot (a set or an extra build) team slot (player `handle`, appearance `k`) plays in team `key`
  --- ("" or nil = the active team); nil when it names none yet.
  function TL.build_ref(key, handle, k)
    local slot = tonumber(call(C.REF_GET, key or "", handle, k or 1))
    return (slot ~= nil and slot >= 0) and slot or nil
  end

  --- Advanced: Makes team slot (player `handle`, appearance `k`) of the team the players wear (TL.playing_set) play build
  --- `slot` of his card, a set or an extra build (nil = no set: his pure card): his current values are kept first (in the
  --- build he played), then the new build is written on him. Answers true when kept.
  function TL.use_build(handle, k, slot)
    local set = TL.playing_set()
    local key = TL.team_key(set)
    if key == nil or state() == nil then
      return false
    end
    local team = { key = key, set = set }
    k = k or 1
    local live = slot_handle(TL.members(set), handle, k)   -- the member (the card or a shadow record) that plays it
    if live ~= nil then store({ key }, live, team, k) end
    if call(C.REF_PUT, key, handle, k, slot or -1) ~= true then
      return false
    end
    if live ~= nil then enter(live, team, k) end
    log("team slot", hex(handle), k, "in", key, "plays", slot ~= nil and ("build " .. slot) or "his pure card")
    return true
  end

  -- Each team slot of card `card` in member list `list` as { [member handle] = appearance }.
  local function appearances(list, card)
    local out = {}
    for _, s in ipairs(played_slots(list)) do
      if s.card == card then out[s.handle] = s.appearance end
    end
    return out
  end

  --- Advanced: Places bank card `handle` once more in team `team` (0 when nil) of team set `set` at member place `place`,
  --- as a shadow record of his own (docs/framework/shadow-records.md) that plays build `build` of his card (a set or an
  --- extra build; nil = a new empty set). His other appearances there keep the builds they play (appearances count in
  --- member order, so their records follow them to their new numbers). Answers the shadow's handle, or nil and why.
  function TL.place_again(set, place, handle, build, team)
    if type(VRFW.team_dock) == "table" and VRFW.team_dock.online() then return nil, "online" end
    local key, recruit = TL.team_key(set), VRFW.recruit
    if key == nil then return nil, "the team set holds no team" end
    if recruit == nil then return nil, "the recruit service is not in this menu" end
    team = team or 0
    handle = card_of(handle)
    TL.sync("before a card is placed again")
    local before = TL.members(set, team)
    if before == nil then return nil, "the team is unreadable" end
    -- what each appearance of the card plays now, by its member handle
    local kept = {}
    for h, k in pairs(appearances(before, handle)) do
      kept[h] = { record = call(C.GET, key, handle, k), build = TL.build_ref(key, handle, k) }
    end
    local shadow, why = call(C.SHADOW_MAKE, handle)
    if type(shadow) ~= "number" then return nil, why end
    local bank = recruit.TEAM_SET_BANK
    local accepted, code = call(VRFW.commands.TEAM_PLACE_CHECK, shadow, set, place, bank, team)
    if accepted ~= true then
      call(C.SHADOW_DROP, shadow)
      return nil, "the game refused the place (" .. tostring(code) .. ")"
    end
    call(VRFW.commands.TEAM_PLACE, set, place, bank, shadow, team)
    local after = TL.members(set, team) or {}
    local now = appearances(after, handle)
    if now[shadow] == nil then
      call(C.SHADOW_DROP, shadow)
      return nil, "the game did not place the shadow"
    end
    -- the records follow their members to their new appearance numbers, then the new one names its build
    for h, k in pairs(now) do
      local was = kept[h]
      if was ~= nil then
        call(C.REF_PUT, key, handle, k, was.build or -1)   -- no build: never the one a removed copy left at that number
        if type(was.record) == "string" and was.record ~= "" then call(C.PUT, key, handle, was.record, k) end
      end
    end
    call(C.REF_PUT, key, handle, now[shadow], build or -1)
    local worn, playing = state(), TL.members(set)
    if worn ~= nil and worn.key == key and worn.set == set and playing ~= nil and contains(playing, shadow) then
      -- the worn team: every member of the card wears the appearance he has now (the shadow first of all), and the worn
      -- state names the new member list, so the sync after the game's placement finds nothing left to write
      local own = { key = key, set = set }
      field_hooks("begin")
      for h, k in pairs(now) do enter(h, own, k, kept[h] and kept[h].record or nil) end
      field_hooks("finish")
      call(C.ACTIVATE, key, set, hex_list(playing), false, worn.base and worn.base.key or "", worn.base and hex_list(worn.base.members) or "")
    end
    log("card", hex(handle), "placed again in", key, "place", place, "as", hex(shadow), "appearance", now[shadow])
    return shadow
  end

  --- Advanced: Makes a new set of player `handle`'s card after his highest set: the empty build, or build field text
  --- `text` with `match` (docs/plans/bank-sets.md). Answers its slot, or nil and why.
  function TL.set_create(handle, text, match)
    local slot, how = call(C.SET_CREATE, handle, text or "", match or "")
    slot = tonumber(slot)
    if slot == nil or slot < 0 then
      return nil, how
    end
    return slot, how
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

  --- Advanced: The TL.set_wear slot of a player's own card as it is with no set (the empty build).
  TL.OWN_CARD = 0
  -- The CMND_VRFW_PLAYER_SET_WEAR slot that ends a wear (0 is his own card).
  local WEAR_ENDED = -1

  -- The build field text of the build team slot (card `handle`, appearance `k`) of team `key` plays; "" (the empty
  -- build) when it names none or its build is unreadable.
  local function slot_build_text(key, handle, k)
    local ref = TL.build_ref(key, handle, k)
    local text = ref ~= nil and call(C.BUILD_GET, handle, ref) or nil
    return type(text) == "string" and text or ""
  end

  -- Stores what every appearance that plays build `slot` of player `handle`'s card in the worn team wears now into it (a
  -- card a screen dresses in another build is left out: what he wears is not this build).
  -- Answers those appearances ({ handle, card, appearance }), the team's key and the team ({ key, set }).
  local function store_playing(handle, slot)
    handle = card_of(handle)
    local set = TL.playing_set()
    local key = TL.team_key(set)
    local team = key ~= nil and { key = key, set = set } or nil
    local playing = {}
    if team ~= nil then
      for _, s in ipairs(played_slots(TL.members(set))) do
        if s.card == handle and TL.build_ref(key, handle, s.appearance) == slot then
          playing[#playing + 1] = s
          local worn = TL.worn_set(s.handle)
          if worn == nil or worn == slot then store({ key }, s.handle, team, s.appearance) end
        end
      end
    end
    return playing, key, team
  end

  -- Deletes build `slot` of player `handle`'s card through store command `command` (EXTRA_DELETE or SET_DELETE); every
  -- team slot that played it plays his pure card (owner 2026-12-21: no set takes its place), written on him at once
  -- when he plays it in the worn team (while a screen dresses him in a build, at the end of that wear: the deleted
  -- build's values never stay on him). Answers true and how many team slots played it.
  local function delete_build(command, handle, slot)
    for _, w in ipairs(R.delete_watchers) do
      if w.gone ~= nil then
        local ok, why = pcall(w.gone, card_of(handle), slot)
        if not ok then log("delete watcher failed for", hex(handle), slot, tostring(why)) end
      end
    end
    local playing, key, team = store_playing(handle, slot)
    local deleted, renewed = call(command, handle, slot)
    if deleted ~= true then
      return false, 0
    end
    for _, s in ipairs(playing) do
      local w = wearing[s.handle]
      if w ~= nil then
        w.before = slot_build_text(key, handle, s.appearance)
      else
        enter(s.handle, team, s.appearance)
      end
    end
    return true, tonumber(renewed) or 0
  end

  --- Advanced: The lines the delete question of build `slot` of player `handle`'s card adds: what else is lost with it
  --- (R.delete_watcher), in order; empty when nothing.
  function TL.delete_notes(handle, slot)
    local out = {}
    for _, w in ipairs(R.delete_watchers) do
      if w.notes ~= nil then
        local ok, lines = pcall(w.notes, card_of(handle), slot)
        if not ok then
          log("delete notes failed for", hex(handle), slot, tostring(lines))
        else
          for _, line in ipairs(type(lines) == "table" and lines or {}) do out[#out + 1] = line end
        end
      end
    end
    return out
  end

  --- Advanced: Deletes extra build `slot` of player `handle`'s card (the delete watchers undo what it held first); every team
  --- slot that played it plays his pure card. Answers true and how many team slots played it.
  function TL.extra_delete(handle, slot)
    return delete_build(C.EXTRA_DELETE, handle, slot)
  end

  --- Advanced: Keeps extra build `slot` of player `handle`'s card as a set once its fusion is undone: what he wears stays on
  --- him and every team slot that played the build plays the set. Answers the set's slot, nil when refused.
  function TL.extra_keep(handle, slot)
    local playing, key = store_playing(handle, slot)
    local at = tonumber(call(C.EXTRA_KEEP, handle, slot)) or -1
    if at < 0 then
      return nil
    end
    local w = wearing[handle]
    if w ~= nil and w.slot == slot then w.slot = at end
    for _, s in ipairs(playing) do
      -- a screen dresses him in a build: the end of that wear puts the build on him as it is now, without its fusion
      local dressed = wearing[s.handle]
      if dressed ~= nil then dressed.before = slot_build_text(key, handle, s.appearance) end
    end
    return at
  end

  --- Advanced: Deletes set `slot` of player `handle`'s card; every team slot that played it plays his pure card and
  --- stays in its team (owner 2026-12-21, replaces docs/plans/bank-sets.md §7 Q4). Answers true and how many team slots
  --- played it.
  function TL.set_delete(handle, slot)
    return delete_build(C.SET_DELETE, handle, slot)
  end

  -- Team slots "<key>\31<appearance>" joined by "\30" as { { key, appearance } }.
  local function team_slots_of(text)
    local out = {}
    for entry in tostring(text or ""):gmatch("[^\30]+") do
      local key, k = entry:match("^(.*)\31(%d+)$")
      if key ~= nil then out[#out + 1] = { key = key, appearance = tonumber(k) } end
    end
    return out
  end

  -- The dock numbers of the teams that hold team slot list `slots` ({ { key, appearance } }) now, sorted, each once,
  -- and the keys of those teams ({ [team key] = true }); `teams` = every team of the save with its members and numbers.
  local function holding_docks(slots, teams)
    local by_key, seen, out, keys = {}, {}, {}, {}
    for _, team in ipairs(teams) do by_key[team.key] = team end
    for _, s in ipairs(slots) do
      local team = by_key[s.key]
      local number = team ~= nil and tonumber(team.number) or nil
      if number ~= nil and slot_handle(team.handles, s.handle, s.appearance) ~= nil then
        keys[s.key] = true
        if not seen[number] then
          seen[number] = true
          out[#out + 1] = number
        end
      end
    end
    table.sort(out)
    return out, keys
  end

  -- The bank order of two builds (docs/plans/bank-sets.md answer 6, 11): sets some team holds by their lowest dock, then
  -- sets no team holds by creation, then extra builds by slot.
  local function bank_before(a, b)
    if a.locked ~= b.locked then return not a.locked end
    if a.locked then return a.slot < b.slot end
    local da, db = a.teams[1], b.teams[1]
    if (da ~= nil) ~= (db ~= nil) then return da ~= nil end
    if da ~= nil and da ~= db then return da < db end
    if a.made ~= b.made then return a.made < b.made end
    return a.slot < b.slot
  end

  --- Advanced: Every team of the save with its members now ({ { key, number, handles } }, the team source's list): what
  --- TL.sets reads the dock numbers of a set from.
  function TL.teams_now()
    local set = TL.active_set()
    return all_teams(TL.team_key(set), set)
  end

  --- Advanced: The builds of player `handle`'s card in bank order (docs/plans/bank-sets.md): { { slot, kind, name,
  --- made, teams = { dock numbers of the teams that hold a team slot playing it now }, keys = { [team key] = true } of
  --- those teams, locked = true for an extra build
  --- (miximax / change), partner = card id, partner_handle } } (name nil = the automatic one). `teams` (optional) is
  --- TL.teams_now() read once by a caller that asks for many cards.
  function TL.sets(handle, teams)
    handle = card_of(handle)
    local text = call(C.SET_LIST, handle)
    teams = teams or TL.teams_now()
    local out = {}
    for line in tostring(text or ""):gmatch("[^\n]+") do
      local slot, kind, name, made, slots, partner, partner_hex =
        line:match("^(%d+)\t([^\t]*)\t([^\t]*)\t(%d+)\t([^\t]*)\t([^\t]*)\t(%x*)$")
      if slot ~= nil then
        local held = team_slots_of(slots)
        for _, s in ipairs(held) do s.handle = handle end
        local docks, keys = holding_docks(held, teams)
        out[#out + 1] = { card = handle, slot = tonumber(slot), kind = kind, name = name ~= "" and name or nil, made = tonumber(made),
          teams = docks, keys = keys, locked = tonumber(made) == 0,
          partner = partner ~= "" and partner or nil, partner_handle = partner_hex ~= "" and handle_of(partner_hex) or nil }
      end
    end
    table.sort(out, bank_before)
    return out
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

  --- Advanced: The build slot a screen dresses card `handle` in now through TL.set_wear, also a screen under this one (the
  --- bank, under the skill board it opened: each menu has its own `wearing`, the store knows them all); TL.OWN_CARD = his
  --- own card with no set, nil when none.
  function TL.worn_set(handle)
    local w = wearing[handle]
    if w ~= nil then return w.slot end
    local slot = call(C.SET_WORN, handle)
    return type(slot) == "number" and slot >= 0 and slot or nil
  end

  --- Advanced: The menu event of a worn build's change (VRFW.team_loadout_setup.WORN_EVENT, kept there).
  TL.WORN_EVENT = R.WORN_EVENT

  --- Advanced: The value of field `field` each card of `handles` was dressed in, as the store keeps it now: the build a
  --- screen makes him wear (TL.set_wear), else the record of the team slot he wears; { [charaStHdl] = value }, a card
  --- that wears none left out. A field's collect reads here the parts of his build that are not on him.
  function TL.worn_values(handles, field)
    local out, st = {}, state()
    local wear = st ~= nil and worn_by(st) or {}
    for _, h in ipairs(handles) do
      local worn, t = TL.worn_set(h), wear[h]
      if worn ~= nil then
        out[h] = worn == TL.OWN_CARD and "" or call(C.BUILD_GET, h, worn) or nil
      elseif t ~= nil then
        out[h] = parse(call(C.GET, t.key, h, t.appearance))[field]
      end
    end
    return out
  end

  -- Writes value `value` of build field `field` on card `handle` (only that field: the others stay as they are).
  -- Answers true when a part was blocked, and the value to keep instead of `value` (nil when it stands).
  local function write_build(handle, field, value)
    field_hooks("begin")
    local blocked, changed = TL.apply(OWN_SIDE, handle, field .. "=" .. value, nil, false, nil)
    field_hooks("finish")
    return blocked, changed ~= nil and changed[field] or nil
  end

  -- The other members of the worn team (worn state `st`) that play build `slot` of card `card` (his shadow records) wear
  -- it as the store keeps it now; else they would keep the values it had before the change in it.
  local function enter_others(st, handle, card, slot)
    local list, cards = {}, shadow_cards()
    for h, t in pairs(st ~= nil and worn_by(st) or {}) do
      if h ~= handle and card_of(h, cards) == card and TL.build_ref(t.key, card, t.appearance) == slot then
        list[#list + 1] = { handle = h, team = t }
      end
    end
    if #list == 0 then return end
    field_hooks("begin")
    for _, e in ipairs(list) do enter(e.handle, e.team, e.team.appearance) end
    field_hooks("finish")
  end

  --- Advanced: Puts the build of his team slot on player `handle` of the worn team once more (a part another player held
  --- is free now); false when he plays in no worn team.
  function TL.wear_again(handle)
    local st = state()
    local team = st ~= nil and worn_by(st)[handle] or nil
    if team == nil then return false end
    field_hooks("begin")
    enter(handle, team, team.appearance)
    field_hooks("finish")
    return true
  end

  -- Ends the wear of card `handle`: what he wears now goes into the build when it changed (an edit made while he wore
  -- it; a set two or more teams play asks first, TL.shared_change), then he wears the value he wore before again (the
  -- build's new value when the team he wears plays that build). His own card holds no build: nothing is kept from it.
  -- Call from a coroutine that may show a window.
  local function wear_end(handle)
    local w = wearing[handle]
    -- a screen over this one may have turned the build into a set (TL.extra_keep): the store names the slot it has now,
    -- before he is read, so the parts of his build that wait are read from it
    local slot = tonumber(call(C.SET_WORN, handle)) or WEAR_ENDED
    if slot ~= WEAR_ENDED then w.slot = slot end
    local now = parse(TL.collect(handle))[w.field]   -- read while the store still answers the build he wears
    wearing[handle] = nil
    call(C.SET_WEAR, handle, WEAR_ENDED)
    local back = w.before
    if w.slot ~= TL.OWN_CARD and now ~= nil and now ~= w.value then
      local st = state()
      local worn = st ~= nil and worn_by(st)[handle] or nil
      local plays = worn ~= nil and TL.build_ref(worn.key, handle, worn.appearance) == w.slot
      -- a set two or more teams play: the edit goes to all of them or to a copy (the team in use moves to it when it
      -- played the set)
      local target = TL.shared_change(handle, w.slot, w.value, now, plays and worn.key or nil, plays and worn.appearance or nil)
      if target ~= w.slot or call(C.BUILD_PUT, handle, w.slot, now, w.match or "") == true then
        if plays then
          back = now
        end
        enter_others(st, handle, card_of(handle), target)
        log("set wear", hex(handle), "build", w.slot, "kept the edits made while he wore it in build", target)
      else
        log("set wear", hex(handle), "build", w.slot, "refused the edits made while he wore it")
      end
    end
    local _, keep = write_build(handle, w.field, back)
    local st = keep ~= nil and state() or nil
    local t = st ~= nil and worn_by(st)[handle] or nil
    if t ~= nil then
      call(C.PUT, t.key, handle, with_values(call(C.GET, t.key, handle, t.appearance), { [w.field] = keep }), t.appearance)
    end
    log("set wear", hex(handle), "build", w.slot, "ended")
  end

  --- Advanced: Makes card `handle` wear build `slot` of his card (a set or an extra build) while a screen shows or edits
  --- it (docs/plans/bank-sets.md §3.2): his build field value is kept, the build's is written on him. `slot` nil ends
  --- it: an edit made meanwhile goes into the build, then he wears what he wore before. A screen ends every wear it
  --- began before it closes (a team switch meanwhile would keep the worn build as his team record). `slot`
  --- TL.OWN_CARD dresses him in his own card as it is with no set (the empty build: default moves, no equipment, no
  --- training), the bank's base card (owner 2026-12-21: it never shows anything of his sets). Answers true (and
  --- TL.BLOCKED when a part was left out because another player holds it), or false and why.
  function TL.set_wear(handle, slot)
    local w = wearing[handle]
    if slot == nil then
      if w ~= nil then
        wear_end(handle)
        VRFW.menu_event.emit(TL.WORN_EVENT, handle)
      end
      return true
    end
    if w ~= nil and w.slot == slot then
      return true
    end
    local field = call(C.BUILD_FIELD)
    if type(field) ~= "string" or field == "" then
      return false, "no build field"
    end
    local text, match = "", ""
    if slot ~= TL.OWN_CARD then
      text, match = call(C.BUILD_GET, handle, slot)
    end
    if type(text) ~= "string" then
      return false, "no build " .. tostring(slot)
    end
    if w ~= nil then
      wear_end(handle)
    end
    local before = parse(TL.collect(handle))[field]
    if before == nil then
      return false, "his build field reads nothing"
    end
    local blocked, keep = write_build(handle, field, text)
    if keep ~= nil and slot ~= TL.OWN_CARD then call(C.BUILD_PUT, handle, slot, keep, match or "") end
    wearing[handle] = { slot = slot, field = field, match = match, before = before }
    wearing[handle].value = parse(TL.collect(handle))[field]
    log("set wear", hex(handle), "wears build", slot, blocked and "(a part another player holds left out)" or "")
    call(C.SET_WEAR, handle, slot)
    VRFW.menu_event.emit(TL.WORN_EVENT, handle)
    return true, blocked and TL.BLOCKED or nil
  end

  --- Advanced: The build player `handle` plays now, for a change that belongs to the team it is made in alone (owner
  --- 2026-12-21, a miximax): answers its slot and how it was found. "worn": the build a screen dresses him in
  --- (TL.set_wear). "team": the set his team slot plays in the team he wears (the shown or active team), no other
  --- team plays it. "copy": that set was played by two or more teams: a new set holding what he wears now takes its
  --- place in this team, the others keep the set as it was. "made": his team slot named none: `make(handle)` makes
  --- a build for it and answers its slot (nil = none) and true when it is a normal set, not an extra build; his team slot plays it from now. The third answer undoes a "copy"
  --- or "made" (the team slot plays what it played before, the new build is deleted) for a change that failed. nil
  --- when he plays in no team, a screen dresses him in his own card (TL.OWN_CARD) or no build could be made; the caller
  --- makes one outside any team.
  function TL.own_build(handle, make)
    local worn = TL.worn_set(handle)
    if worn ~= nil then
      return worn ~= TL.OWN_CARD and worn or nil, "worn"
    end
    local st = state()
    local t = st ~= nil and worn_by(st)[handle] or nil
    if t == nil then
      return nil
    end
    local card, k = card_of(handle), t.appearance or 1
    local old = TL.build_ref(t.key, card, k)
    local slot, how, plain = old, "team", true
    if slot == nil then
      how = "made"
      if make ~= nil then slot, plain = make(handle) end
    elseif TL.set_teams(card, slot) >= 2 then
      local field = call(C.BUILD_FIELD)
      local value = type(field) == "string" and parse(TL.collect(handle, t))[field] or nil
      local _, match = call(C.BUILD_GET, card, slot)
      slot, how = value ~= nil and TL.set_create(card, value, match) or nil, "copy"
    else
      return slot, how
    end
    if slot == nil or call(C.REF_PUT, t.key, card, k, slot) ~= true then
      log("team slot", hex(card), k, "in", t.key, "has no build of its own (" .. how .. "):", tostring(slot))
      return nil
    end
    log("team slot", hex(card), k, "in", t.key, "plays build", slot, "of its own now (" .. how .. ")")
    local made = slot
    return slot, how, function()
      call(C.REF_PUT, t.key, card, k, old or -1)
      call(plain and C.SET_DELETE or C.EXTRA_DELETE, card, made)
      log("team slot", hex(card), k, "in", t.key, "plays", tostring(old), "again; build", made, "deleted")
    end
  end

  -- The text keys of a set card (mods/VRFW/Features/Docks/Texts/player_sets.toml); the automatic name of each extra build
  -- kind is named by the mod that makes them (TL.extra_names).
  local SET_TEXT = { NAME = "VRFW.PlayerSetName", TEAMS = "VRFW.PlayerSetTeams", NO_TEAM = "VRFW.PlayerSetNoTeam" }
  local TEAM_SEPARATOR = " · "  -- between the dock numbers of a set card
  local CHARA_FIELD = 1          -- CHARA_STATUS field: the card's character
  -- Text `key` in the game's language with every <KEY> of `values` replaced.
  local function set_text(key, ...)
    local s = call(C.TEXT_GET, VRFW.crc32(key))
    return VRFW.text_fold.fill_template(type(s) == "string" and s or "", ...)
  end

  -- The texts of the question after an edit of a set several teams play (Texts/player_sets.toml).
  local SHARED_TEXT = { ASK = "VRFW.PlayerSetSharedAsk", ALL = "VRFW.PlayerSetSharedAll", COPY = "VRFW.PlayerSetSharedCopy" }

  --- Advanced: How many teams play build `slot` of player `handle`'s card now (their current members; TL.sets);
  --- `teams` = TL.teams_now() when the caller has it.
  function TL.set_teams(handle, slot, teams)
    for _, s in ipairs(TL.sets(handle, teams)) do
      if s.slot == slot then
        local n = 0
        for _ in pairs(s.keys or {}) do n = n + 1 end
        return n
      end
    end
    return 0
  end

  -- The question for player `handle` (`n` teams): true for «all», false for «copy». Back shows it again (the edit is
  -- made: it must go somewhere); a window that never comes up counts as «all», and so does a caller outside a
  -- coroutine (no window can wait there), with a log line naming it.
  local function ask_all(handle, n)
    local _, main = coroutine.running()
    if main then
      log("shared set of", hex(handle), "changed where no window can show: the edit goes to all", n, "teams")
      return true
    end
    local name = call(C.CHARA_NAME, call(C.CHARA_STATUS, handle, CHARA_FIELD))
    local text = set_text(SHARED_TEXT.ASK, n, type(name) == "string" and name or "")
    while true do
      local all, chosen = VRFW.question.ask(text, { buttons = { SHARED_TEXT.ALL, SHARED_TEXT.COPY } })
      if all or chosen == nil then return true end
      if chosen == 1 then return false end
    end
  end

  --- Advanced: After a screen changed build `slot` of player `handle`'s card from build field value `before` to `now`
  --- (owner 2026-12-09: asked on leaving the screen, only when something changed): when two or more teams play it,
  --- asks «Este set de {2} lo usan {1} equipos. ¿Cambiar en todos o crear copia?». «All» answers `slot` (the caller
  --- keeps `now` there: every team plays it). «Copy» makes a new set holding `now`, team slot (`key`, appearance `k`)
  --- plays it (nil `key`: no team moves, owner: a bank copy of a set the team in use does not play stays in no team),
  --- the set keeps `before`, and answers the copy's slot. One team or none answers `slot` with no question. Call only
  --- from a callback or coroutine that may show a window.
  function TL.shared_change(handle, slot, before, now, key, k)
    if now == nil or now == before then
      return slot
    end
    local card = card_of(handle)
    local n = TL.set_teams(card, slot)
    if n < 2 or ask_all(handle, n) then
      return slot
    end
    local _, match = call(C.BUILD_GET, card, slot)
    local copy, why = TL.set_create(card, now, match)
    if copy == nil then
      log("shared set", hex(card), slot, "not copied:", tostring(why), "- the edit goes to every team")
      return slot
    end
    if key ~= nil then call(C.REF_PUT, key, card, k or 1, copy) end
    if type(before) == "string" then call(C.BUILD_PUT, card, slot, before, match or "") end
    log("shared set", hex(card), slot, "played by", n, "teams: the edit went to the new set", copy)
    return copy
  end

  --- Advanced: Keeps build field value `value` at once in the build player `handle` (a card or a shadow record) wears: the
  --- one a screen dresses him in (TL.set_wear), else the one his own team slot plays in the worn team (a set two or more
  --- teams play asks first, TL.shared_change; a slot that names none gets a set of its own). A screen's own card
  --- (TL.OWN_CARD) and a player of no worn team hold no build: nothing is kept. Answers true when kept. Call only from a
  --- callback or coroutine that may show a window.
  function TL.keep_build(handle, value)
    local worn = TL.worn_set(handle)
    if worn ~= nil then
      if worn == TL.OWN_CARD then return false end
      local _, match = call(C.BUILD_GET, handle, worn)
      return call(C.BUILD_PUT, handle, worn, value, match or "") == true
    end
    local st, field = state(), call(C.BUILD_FIELD)
    local t = st ~= nil and worn_by(st)[handle] or nil
    if t == nil or type(field) ~= "string" or field == "" then return false end
    local card = card_of(handle)
    local slot = TL.build_ref(t.key, card, t.appearance)
    if slot ~= nil then
      local before = call(C.BUILD_GET, card, slot)
      if TL.shared_change(handle, slot, before, value, t.key, t.appearance) ~= slot then return true end
      local _, match = call(C.BUILD_GET, card, slot)
      if call(C.BUILD_PUT, card, slot, value, match or "") ~= true then return false end
      enter_others(st, handle, card, slot)
      return true
    end
    local n = call(C.PUT, t.key, handle, with_values(TL.collect(handle, t), { [field] = value }), t.appearance)
    return type(n) == "number" and n > 0
  end

  -- The players of the team in use whose set two or more teams play, before an edit screen opens: { { handle, card,
  -- k, slot, before } }; nil when none (or no team in use). A card a screen wears a set on (TL.set_wear)
  -- is left out: the wear's end asks for him.
  local function shared_snapshot()
    local set = TL.playing_set()
    local key, field = TL.team_key(set), call(C.BUILD_FIELD)
    local members = key ~= nil and state() ~= nil and TL.members(set) or nil
    if members == nil or type(field) ~= "string" or field == "" then return nil end
    local teams, out = TL.teams_now(), {}
    for _, s in ipairs(played_slots(members)) do
      local slot = TL.worn_set(s.card) == nil and TL.build_ref(key, s.card, s.appearance) or nil
      if slot ~= nil and TL.set_teams(s.card, slot, teams) >= 2 then
        out[#out + 1] = { handle = s.handle, card = s.card, k = s.appearance, slot = slot, key = key,
          before = parse(TL.collect(s.handle))[field] }
      end
    end
    return #out > 0 and { field = field, players = out } or nil
  end

  -- After an edit screen: each player of snapshot `snap` whose build changed, and whose set does not hold the change
  -- already (a bank wear kept it and asked), is asked about (TL.shared_change); «all» keeps the new build in his set at
  -- once, so every team plays it.
  local function shared_check(snap)
    for _, p in ipairs(snap ~= nil and snap.players or {}) do
      local now = parse(TL.collect(p.handle))[snap.field]
      local held, match = call(C.BUILD_GET, p.card, p.slot)
      -- another screen asked already: the set holds the change, or the team moved to a copy
      local asked = now == held or TL.build_ref(p.key, p.card, p.k) ~= p.slot
      if now ~= nil and now ~= p.before and not asked then
        local target = TL.shared_change(p.handle, p.slot, p.before, now, p.key, p.k)
        if target == p.slot then
          call(C.BUILD_PUT, p.card, p.slot, now, match or "")
        end
      end
    end
  end

  --- Advanced: Marks the start of an edit of the team in use's players by a session that is no menu of its own (the
  --- passive editor on the player page): answers a token for TL.edit_end, nil when no player's set is shared.
  function TL.edit_begin()
    return shared_snapshot()
  end

  --- Advanced: Ends the edit TL.edit_begin started: asks about each shared set that changed (TL.shared_change). Call
  --- from a coroutine that may show a window.
  function TL.edit_end(token)
    if token ~= nil then shared_check(token) end
  end

  -- The menu events an edit screen sends when it opens and closes (payload: its stem); the screens it opens from hear
  -- them in their own Lua state, read the snapshot there and ask there.
  local EDIT_EVENT = { OPEN = "VRFW.team_loadout.edit_open", CLOSE = "VRFW.team_loadout.edit_close",
    ASKING = "VRFW.team_loadout.edit_asking" }
  -- In a screen edit screens open from: the snapshot of the edit screen open now, the one of a closed edit screen
  -- waiting for its question at the next step, and the question's coroutine.
  local edit_open, edit_done, edit_co = nil, nil, nil

  --- Advanced: Menu `stem` edits the players of the team in use (a skill board, the equipment screen), opened from the
  --- menus `back_stems` (the team dock, a lineup screen). When it opens, the menu it opens from reads the builds of
  --- the team's players whose set two or more teams play; when it closes, that menu asks at its next step, its input
  --- off meanwhile, about each one that changed (TL.shared_change; owner 2026-12-09: on leaving, only when something
  --- changed). The two screens run in their own Lua states: they talk through menu events. Nothing runs per frame but
  --- a nil check.
  function TL.edit_screen(stem, back_stems)
    local id = "VRFW.team_loadout.shared." .. stem
    VRFW.host.on(stem, "OnInit", { id = id .. ".open", phase = "before", create = true, fn = function()
      VRFW.menu_event.emit(EDIT_EVENT.OPEN, stem)
    end })
    VRFW.host.on(stem, "FinalizeMenu", { id = id .. ".close", phase = "before", create = true, fn = function()
      VRFW.menu_event.emit(EDIT_EVENT.CLOSE, stem)
    end })
    for _, back in ipairs(back_stems or {}) do
      local menu, owner = R.menu_of(back), id .. "@" .. back
      VRFW.host.on(back, "OnInit", { id = id .. ".listen", phase = "after", create = true, fn = function()
        VRFW.menu_event.on(EDIT_EVENT.OPEN, menu, owner .. ".open", function(edited)
          if edited ~= stem or edit_open ~= nil then return end
          local ok, snap = pcall(shared_snapshot)
          edit_open = ok and snap or nil
          if not ok then log("shared set snapshot failed:", tostring(snap)) end
        end)
        VRFW.menu_event.on(EDIT_EVENT.CLOSE, menu, owner .. ".close", function(edited)
          if edited ~= stem then return end
          edit_done, edit_open = edit_done or edit_open, nil
        end)
        -- another screen of the edit's back screens asks: this one drops its copy of the edit
        VRFW.menu_event.on(EDIT_EVENT.ASKING, menu, owner .. ".asking", function(edited)
          if edited == stem then edit_done = nil end
        end)
      end })
      VRFW.host.on(back, "Step", { id = id .. ".ask", phase = "after", create = true, fn = function()
        if edit_done == nil and edit_co == nil then return end
        if edit_co == nil then
          local snap = edit_done
          edit_done = nil
          VRFW.menu_event.emit(EDIT_EVENT.ASKING, stem)
          edit_co = coroutine.create(function() VRFW.menu_input.while_off(menu, shared_check, snap) end)
        end
        local ok, e = coroutine.resume(edit_co)
        if not ok then log("shared set question failed:", tostring(e)) end
        if not ok or coroutine.status(edit_co) == "dead" then edit_co = nil end
      end })
    end
  end

  -- The automatic name of extra build `set`: its kind's text with the partner's name.
  local function extra_name(set)
    local partner = ""
    if set.partner_handle ~= nil then
      local n = call(C.CHARA_NAME, call(C.CHARA_STATUS, set.partner_handle, CHARA_FIELD))
      partner = type(n) == "string" and n or ""
    end
    local key = R.extra_name_keys[set.kind]
    return key ~= nil and set_text(key, partner) or partner
  end

  -- The automatic name a mod gives set `set` (R.set_namer), nil when none does.
  local function named_set(set)
    for _, namer in ipairs(R.set_namers) do
      local ok, name = pcall(namer, set.card, set.slot)
      if not ok then
        log("set namer failed for", hex(set.card or 0), tostring(set.slot), tostring(name))
      elseif type(name) == "string" and name ~= "" then
        return name
      end
    end
    return nil
  end

  --- Advanced: The texts of a set card (docs/plans/bank-sets.md §4.2), shared by every screen that draws one: `set` is
  --- an entry of TL.sets or { base = true } for the own card of a player without builds. Answers { name = its own
  --- name, else its extra build kind's automatic name, a mod's name for it (R.set_namer) or «Set N» (nil for the base
  --- card), teams = its dock numbers as
  --- «2 · 35» ("" when none), line = «In teams: 2 · 35» / «In no team» ("" for the base card) }.
  function TL.set_label(set)
    if set.base then
      return { name = nil, teams = "", line = "" }
    end
    local name = set.name
    if name == nil then
      name = set.locked and extra_name(set) or named_set(set) or set_text(SET_TEXT.NAME, set.slot)
    end
    local docks = {}
    for i, n in ipairs(set.teams or {}) do
      docks[i] = tostring(n)
    end
    local teams = table.concat(docks, TEAM_SEPARATOR)
    return { name = name, teams = teams,
      line = #docks > 0 and set_text(SET_TEXT.TEAMS, teams) or set_text(SET_TEXT.NO_TEAM) }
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
    local wear, live = worn_by(st), {}
    for _, h in ipairs(members) do
      if wear[h] ~= nil and wear[h].key == key then
        live[#live + 1] = h
      else
        local record = call(C.GET, key, h)
        if type(record) == "string" and record ~= "" then
          out[h] = record
        end
      end
    end
    -- the players who wear this team's build now: their current values, every field read once for all of them
    for h, record in pairs(TL.collect_all(live, { key = key, set = set })) do
      if record ~= "" then
        out[h] = record
      end
    end
    return out
  end

  --- Advanced: The records team `key` keeps for players `handles` (a team in no team set: a mod's stored team),
  --- { [charaStHdl] = record } (team slot appearance 1); a player with none kept is left out.
  function TL.kept_records(key, handles)
    local out = {}
    if type(key) ~= "string" or type(handles) ~= "table" or state() == nil then
      return out
    end
    for _, h in ipairs(handles) do
      local record = call(C.GET, key, h)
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
    local f = R.source ~= nil and R.source[name] or nil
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
  --- has none there; build = the build slot it plays (a set or an extra build; nil = none yet). nil when no team is
  --- usable. `teams` (optional) = TL.teams_now() read by the caller for this same step (one read of the source's
  --- list for keep_gone_teams and dock_slots: a team source of 999 templates takes milliseconds to list).
  function TL.dock_slots(handle, field, teams)
    if state() == nil or VRFW.dock_slots == nil then
      return nil
    end
    local set = TL.playing_set()
    local key = TL.team_key(set)
    if type(teams) ~= "table" or R.source == nil or R.source.teams == nil then
      teams = all_teams(key, set)
    end
    if R.source == nil or R.source.teams == nil then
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
  --- no dock has it now) go; the sets their team slots played stay on the cards, and a value of field `field` a record
  --- still holds becomes a set of the card (once per text; `no_build` = a value of the field that is no build, left
  --- out). Answers how many values became sets and how many teams went. `teams` (optional) = the source's list
  --- (TL.teams_now()) read by the caller for this same step.
  function TL.keep_gone_teams(field, no_build, teams)
    if state() == nil or type(field) ~= "string" then
      return 0, 0
    end
    local prefix = source_call("prefix")
    if type(teams) ~= "table" then teams = source_call("teams") end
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
end
