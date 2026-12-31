-- Internal:
-- lua_patch.scope: every (a team placed or made active in any menu makes the players wear its builds there)
-- Team loadouts, the part every menu needs (docs/framework/team-loadout.md): the registry of the fields and of the team
-- source, the team the players wear, and the hooks that follow a placement or a new active team. The rest of the
-- service is the lazy library VRFW.team_loadout (018_team_loadout.lua): a menu loads it on its first use, and the hooks
-- load it only when a switch has players to write.
if VRFW.team_loadout_setup == nil then
  local R = { fields = {}, source = nil, extra_name_keys = {}, set_namers = {}, delete_watchers = {}, place_sets = {}, set_placements = {}, moved = {} }
  --- Advanced: The team loadout's registry (fields, team source, extra build names) and the worn team's reads; the
  --- service itself is VRFW.team_loadout.
  VRFW.team_loadout_setup = R

  local C = {
    STATE = VRFW.commands.VRFW_TEAM_LOADOUT_STATE,
    SHOW = VRFW.commands.VRFW_TEAM_LOADOUT_SHOW,
    SHOWN = VRFW.commands.VRFW_TEAM_LOADOUT_SHOWN,
    PUBLISH = VRFW.commands.VRFW_TEAM_LOADOUT_PUBLISH,
    MENU_EXISTS = VRFW.commands.IS_EXIST_MENU_OBJECT,
    VS_TEAM = VRFW.commands.GET_VS_USE_TEAM_SET,
    MEMBERS = VRFW.commands.VRFW_TEAM_LOADOUT_MEMBERS,
  }
  -- The lineup screen's menu object: the players wear the team it shows. The game opens soccer_formation_menu with the
  -- script team_dock_formation_menu: asked by the script's name it never exists, so every menu that opened over a lineup
  -- let the shown team go and the lineup's next step wore it again (owner log 2026-12-14: 46 switches in two minutes).
  local LINEUP = VRFW.name_ids.soccer_formation_menu

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW.team_loadout")
    logger(...)
  end
  --- Internal: Log function of the team loadout.
  R.log = log

  local function call(id, ...)
    return VRFW.host.command(id, ...)
  end
  --- Internal: A game command of the team loadout.
  R.call = call

  --- Internal: The handle a hex word names.
  function R.handle_of(word)
    return tonumber(word, 16)
  end
  local handle_of = R.handle_of

  --- Internal: The comma-separated words of `text`.
  function R.split(text)
    local out = {}
    for w in tostring(text or ""):gmatch("[^,]+") do
      out[#out + 1] = w
    end
    return out
  end
  local split = R.split

  --- Internal: The handles of the comma-separated hex words of `text`.
  function R.handles(text)
    local list = {}
    for _, w in ipairs(split(text)) do
      list[#list + 1] = handle_of(w)
    end
    return list
  end


  --- Advanced: Registers a mod's per-player field `key` = "<Mod>.<name>": spec.collect(member, team) gives the value (one line
  --- of text or a number, nil = none), spec.apply(side, member, value, team) writes it, spec.default(member, team)
  --- (optional) writes what a player gets in a team that has no value of him yet and may answer a second value to keep there, spec.leave(member, team) (optional) writes
  --- what a player carries once he left the active team for none of the new one. An online mod's team payload fields take the same shape.
  --- spec.apply answers VRFW.team_loadout.BLOCKED when a part was refused because another player holds it (an item, a move copy),
  --- else nil, and second the value to keep in place of `value` (nil = `value` stands): a value may note the parts that
  --- could not be written, so the next collect does not take them for removed ones (VRFW.team_loadout.worn_values).
  --- spec.unfinished(value) (optional) answers true for such a value: it is written again even on a player who wears it.
  --- spec.holds(member) (optional) answers true when the player wears a part another card was refused in this switch: only
  --- such players leave their team to free it (without it every player who could hold one leaves).
  --- spec.begin() / spec.finish() (optional) run once around every switch that writes a player (a batch: one read cache,
  --- one refresh). spec.collect_many(members, team) (optional) gives the values of several players at once,
  --- { [handle] = value } (TL.records_of: a whole team's records in one go).
  function R.field(key, spec)
    if type(key) ~= "string" or not key:find(".", 1, true) or type(spec) ~= "table" then
      return false, "a field needs a key <Mod>.<name> and a spec table"
    end
    if type(spec.collect) ~= "function" or type(spec.apply) ~= "function" then
      return false, "a field needs collect and apply functions"
    end
    if spec.default ~= nil and type(spec.default) ~= "function" then
      return false, "a field's default must be a function"
    end
    for _, name in ipairs({ "leave", "begin", "finish", "collect_many", "unfinished", "undressed", "holds" }) do
      if spec[name] ~= nil and type(spec[name]) ~= "function" then
        return false, "a field's " .. name .. " must be a function"
      end
    end
    R.fields[key] = { collect = spec.collect, apply = spec.apply, default = spec.default, leave = spec.leave,
      begin = spec.begin, finish = spec.finish, collect_many = spec.collect_many, unfinished = spec.unfinished,
      undressed = spec.undressed, holds = spec.holds }
    return true
  end

  --- Advanced: Sets the source of the teams: spec.key(team set) -> the team's stable key (nil = no team), spec.teams() -> every
  --- team of the save as { { key, number, handles = { charaStHdl } } } (number = the dock the player sees it as, from 1),
  --- spec.migrate() (optional) puts the source's own older per-team records in (TL.keep) before a switch. Optional for
  --- the dock slots (section 6c of docs/framework/team-loadout.md): spec.capacity() -> how many docks the save keeps,
  --- spec.name(number) -> a dock's team name, spec.emblem(number) -> its crest (emblem id), spec.prefix() -> the text every key of the source starts with. Without a
  --- source a team is its team set.
  function R.set_source(spec)
    if type(spec) ~= "table" or type(spec.key) ~= "function" then
      return false, "a source needs a key function"
    end
    for _, name in ipairs({ "teams", "migrate", "capacity", "name", "emblem", "prefix" }) do
      if spec[name] ~= nil and type(spec[name]) ~= "function" then
        return false, "a source's " .. name .. " must be a function"
      end
    end
    --- Internal: loadout source spec given to the module.
    R.source = spec
    return true
  end

  --- Advanced: The stable key of the team in team set `set`; nil when that set holds no team.
  function R.team_key(set)
    if type(set) ~= "number" or set < 0 then
      return nil
    end
    if R.source ~= nil then
      local ok, key = pcall(R.source.key, set)
      if not ok then
        log("team source failed for team set", set, tostring(key))
        return nil
      end
      return type(key) == "string" and key ~= "" and key or nil
    end
    return "team_set" .. tostring(set)
  end

  --- Advanced: The member handles of team `team` (the playing team when nil) of team set `set`; nil when unreadable.
  function R.members(set, team)
    local text = call(C.MEMBERS, set, team)
    if type(text) ~= "string" then
      return nil
    end
    return R.handles(text)
  end

  --- Advanced: The menu event a screen sends with a card's handle when the build he wears changed under the plate that
  --- shows him (VRFW.team_loadout.set_wear): every set card is the same handle, so the plate redraws him as a new player
  --- (VRFW.plate_redraw). Here, not in the library: a listener (every player plate) names it without loading the
  --- library (2026-12-11: the plate loaded the 78 KB library in each opening for this name alone).
  R.WORN_EVENT = "VRFW.team_loadout.worn"

  --- Advanced: The team set of the active team; nil when the game does not answer.
  function R.active_set()
    local set = call(C.VS_TEAM)
    return (type(set) == "number" and set >= 0) and set or nil
  end

  --- Internal: The menu object the screen script `stem` runs in (its own name, but the lineup's).
  function R.menu_of(stem)
    return stem == "team_dock_formation_menu" and LINEUP or VRFW.crc32(stem)
  end

  --- Internal: True in the lineup screen's own script (set by its patch).
  R.in_lineup = false

  -- True while the lineup screen is up (this VM is the lineup's, or the menu object exists).
  local function lineup_up()
    return R.in_lineup == true or VRFW.host.menu_command(C.MENU_EXISTS, LINEUP) == true
  end

  --- Advanced: The team set whose builds the players wear: the team the lineup screen shows while it is up (a dock that
  --- is not the active one), else the active team; nil when the game does not answer. A shown team whose lineup is gone
  --- is forgotten here.
  function R.playing_set()
    local answer, held = call(C.SHOWN)
    local shown = tonumber(answer)
    if shown ~= nil and shown >= 0 then
      if (held == true or lineup_up()) and R.team_key(shown) ~= nil then
        return shown
      end
      call(C.SHOW, -1)
    end
    return R.active_set()
  end

  --- Internal: The worn state: the team whose builds its members wear (key, set, members) and, while it is a shown team,
  --- the active team whose other players still wear its builds (base = { key, members }); nil when unusable. `bare` =
  --- { [charaStHdl] = true } of the shadow records among them that wear nothing yet: a load of the characters made them
  --- again without items or moves (docs/framework/shadow-records.md §1).
  function R.state()
    local usable, seeded, key, set, members, base_key, base_members, bare_members = call(C.STATE)
    if usable ~= true then
      return nil
    end
    local base = nil
    if type(base_key) == "string" and base_key ~= "" then
      base = { key = base_key, members = R.handles(base_members) }
    end
    local bare = {}
    for _, h in ipairs(R.handles(bare_members)) do bare[h] = true end
    return { seeded = seeded == true, key = key ~= "" and key or nil, set = set, members = R.handles(members), base = base, bare = bare }
  end



  --- Advanced: Names the text key of the automatic name of each extra build kind: `keys` = { [kind] = text key },
  --- {1} in the text is the partner's name (TL.set_label).
  function R.extra_names(keys)
    for kind, key in pairs(keys or {}) do
      R.extra_name_keys[kind] = key
    end
  end

  --- Advanced: Adds `namer(card, slot)` to the namers of the sets that keep their automatic name: the first one that
  --- answers a text names the set (TL.set_label; owner 2026-12-21: a set with a miximax is «Miximax: <partner>»), none
  --- leaves it «Set N». Called when a set card's texts are drawn, never per frame.
  function R.set_namer(namer)
    R.set_namers[#R.set_namers + 1] = namer
  end

  --- Advanced: Adds `watcher` to the watchers of a build's delete: `watcher.notes(card, slot)` answers the lines the
  --- delete question adds (what else is lost with it, nil = none; TL.delete_notes), `watcher.gone(card, slot)` runs
  --- once the player said yes, before the build is deleted (owner 2026-12-21: a set's miximax goes with it).
  function R.delete_watcher(watcher)
    R.delete_watchers[#R.delete_watchers + 1] = watcher
  end

  -- A member placed into a team set by the game's placement command (a swap of the formation screen, the bank's move to
  -- the team): the active team's players carry that team's values at once, before anyone is edited, so a value set
  -- after the swap is never replaced by an older record at the next sync. It runs at the frame after the placement, once
  -- the whole swap is done, and only where this menu reads the active team as the stored state does (a field registered
  -- and the same team key); elsewhere the next sync of a menu that does catches it.
  local placed = false
  -- Bank sets (docs/plans/bank-sets.md §4): the build a card placed from a set card plays in the team he is placed in
  -- ({ [charaStHdl] = build slot }, TL.place_set: R.place_sets), and the placements of such cards this frame
  -- ({ set, team, handle, build }: R.set_placements, named by TL.name_placed_sets).

  local function sync_placed()
    if next(R.fields) == nil then
      return
    end
    local key, st = R.team_key(R.playing_set()), R.state()
    if key == nil or st == nil or not st.seeded or st.key ~= key then
      return
    end
    VRFW.team_loadout.sync("member placed")
  end

  -- The active team set changed outside the team dock (the online room picks the team the match plays; a mode's own
  -- swap): the players wear that team's builds at once, before the match is built from it (owner log 2026-12-11: an
  -- online match played team set 12 with the builds of the team set 7 the dock made active last). A shadow record a load
  -- made again puts his build on here too (player log 2026-12-30: matches played without his items). `why` names the case.
  local active_news = nil
  local function follow_active(why)
    -- the team set in use (VRFW.team_loadout.worn_set) follows the game's active team set whether or not builds are synced
    call(C.PUBLISH)
    if next(R.fields) == nil then
      return
    end
    local st = R.state()
    if st == nil or not st.seeded then
      return
    end
    local set = R.playing_set()
    local key = R.team_key(set)
    if key == nil or (key == st.key and next(st.bare) == nil) then
      return
    end
    log(tostring(why) .. ": the team set in use is " .. tostring(set) .. " (" .. key .. "), the players wore " ..
      tostring(st.key) .. (next(st.bare) ~= nil and ", a load made shadow records again" or "") .. ": switched")
    VRFW.team_loadout.sync(why)
  end

  if VRFW.host ~= nil and VRFW.commands.TEAM_PLACE ~= nil then
    -- The command hooks go in at the first frame, because 085_command_hooks.lua defines hook_command (and
    -- 087_menu_presence.lua the menu news) after this file loads.
    local hooked = false
    -- frame-calls: hooks TEAM_PLACE and CMND_SET_VS_USE_TEAM_SET and listens to the menu news at the first frame, then
    -- syncs only at the frame after a placement (placed) or after news that the active team set may have changed
    -- (active_news); any other frame tests two locals and calls nothing.
    VRFW.host.wrap("PostStep", function(orig)
      return function(...)
        local r = table.pack(orig(...))
        if not hooked and VRFW.host.hook_command ~= nil then
          hooked = true
          if VRFW.commands.SET_VS_USE_TEAM_SET ~= nil then
            VRFW.host.hook_command(VRFW.commands.SET_VS_USE_TEAM_SET, function(nxt, cmd, ...)
              local set_result = table.pack(nxt(cmd, ...))
              active_news = "active team set by a command"
              return table.unpack(set_result, 1, set_result.n)
            end, "VRFW.team_loadout.vs_team")
          end
          local presence = VRFW.menu ~= nil and VRFW.menu.presence or nil
          if presence == nil or not presence.on_change("VRFW.team_loadout.active", function()
            active_news = active_news or "active team checked at a menu change"
          end) then
            log("no menu news in this script: an active team set changed outside the team dock is followed only here " ..
              "through CMND_SET_VS_USE_TEAM_SET")
          end
          -- TEAM_PLACE (set, place, from set, handle, team)
          VRFW.host.hook_command(VRFW.commands.TEAM_PLACE, function(nxt, cmd, set, slot, from, handle, team, ...)
            local placed_result = table.pack(nxt(cmd, set, slot, from, handle, team, ...))
            local build = handle ~= nil and R.place_sets[handle] or nil
            if build ~= nil then
              VRFW.team_loadout.place_set(handle, nil)
              R.set_placements[#R.set_placements + 1] = { set = set, team = team, handle = handle, build = build }
            end
            placed = true
            return table.unpack(placed_result, 1, placed_result.n)
          end, "VRFW.team_loadout")
        end
        if placed then
          placed = false
          if #R.set_placements > 0 then
            local named, why = pcall(VRFW.team_loadout.name_placed_sets)
            if not named then
              log("member placed: naming the set failed", tostring(why))
            end
          end
          local ok, e = pcall(sync_placed)
          if not ok then
            log("member placed: sync failed", tostring(e))
          end
        end
        if active_news ~= nil then
          local why = active_news
          active_news = nil
          local ok, e = pcall(follow_active, why)
          if not ok then
            log(why .. ": sync failed", tostring(e))
          end
        end
        return table.unpack(r, 1, r.n)
      end
    end, { id = "VRFW.team_loadout.member_placed" })
  end

  -- Runs the registrations of the lua_early mods' `_all` files, which load before this file.
  local queue = rawget(VRFW, "team_loadout_queue")
  rawset(VRFW, "team_loadout_queue", nil)
  if type(queue) == "table" then
    for _, register in ipairs(queue) do
      local ok, err = pcall(register, R)
      if not ok then
        log("queued registration failed:", tostring(err))
      end
    end
  end

  -- A bank page that is mounted, or given back, may hold another active team.
  local function wire(TD)
    TD.on("page_changed", "VRFW.team_loadout", function()
      VRFW.team_loadout.sync("team page")
    end)
    TD.on("saved_page_changed", "VRFW.team_loadout", function()
      VRFW.team_loadout.sync("lent team page")
    end)
  end
  if type(VRFW.team_dock) == "table" then
    wire(VRFW.team_dock)
  else
    VRFW.team_dock_queue = VRFW.team_dock_queue or {}
    table.insert(VRFW.team_dock_queue, wire)
  end
end
