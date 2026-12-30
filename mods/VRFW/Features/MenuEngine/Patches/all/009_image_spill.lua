-- lua_patch.scope: menus (replaces funcLuaMenuCommand at load)

-- VRFW › image spill, menu side (every script VM).
if VRFW.image_spill == nil then
  local S = {
    SET_SPRITE = 558735651,
    LOAD_TEX = VRFW.commands.LOAD_MENU_RES_TEXTURE,
    ATLASES = VRFW.commands.VRFW_IMAGE_SPILL_ATLASES,
    FIND = VRFW.commands.VRFW_IMAGE_SPILL_FIND,
    SIBLINGS = VRFW.commands.VRFW_IMAGE_SPILL_SIBLINGS,
    OWN_ATLASES = VRFW.commands.VRFW_SPRITE_REDIRECT_ATLASES,
    OWN_WHOLE_LIST = -2,        -- CMND_VRFW_SPRITE_REDIRECT_ATLASES(-2): every own atlas and its game ids in one text
    OWN_COPIES = -3,            -- CMND_VRFW_SPRITE_REDIRECT_ATLASES(-3, count, menu): a menu loaded `count` copies the framework could not hold
    OWN_PINNED = -4,            -- CMND_VRFW_SPRITE_REDIRECT_ATLASES(-4, count, menu): the framework holds `count` more own atlases a menu loaded
    OWN_OF_SPRITE = -5,         -- CMND_VRFW_SPRITE_REDIRECT_ATLASES(-5, layer, atlas, sprite) -> the own atlas path the sprite is redirected to, or false
    PIN = VRFW.commands.VRFW_TEXTURE_PIN,   -- CMND_VRFW_TEXTURE_PIN(crc, take) -> PIN_NONE / PIN_READY / held and still loading
    PIN_STATES = VRFW.commands.VRFW_TEXTURE_PIN_STATES,   -- CMND_VRFW_TEXTURE_PIN_STATES(paths, one per line) -> one PIN answer digit per path
    PIN_NONE = 0,
    PIN_READY = 1,
    PENDING = VRFW.commands.VRFW_TEXTURE_PENDING,   -- CMND_VRFW_TEXTURE_PENDING(crc) -> true while not ready to draw
    LOG = VRFW.commands.VRFW_LOG,           -- CMND_VRFW_LOG
    atlases = nil,
    any = false,
    found = {},                 -- [atlas][sprite] -> { id, path } or false
    by_path = {},               -- game atlas path -> { { id, path } of a sibling atlas, ... }
    loaded = {},                -- sibling atlas path -> true once asked to load in this VM
    pending = {},               -- "layer slot instance" -> { path, args, box, layer, inst }: a sprite call that is sent again once its atlas has loaded.
    VISIBLE = VRFW.commands.SET_LAYER_VISIBLE,     -- (layer, instance, on): the script's hide bit (nie.exe bit 7 of +0x134)
    IS_VISIBLE = VRFW.commands.IS_LAYER_VISIBLE,
    IS_OPEN = VRFW.commands.IS_OPEN_LAYER,
    -- [layer][instance] -> { set = the last visibility this VM's scripts set on it, waiting = its sprite calls waiting,
    -- shown = what the scripts want after them }
    boxes = {},
    hooked = false,
    own_asked = false,
    own_tries = 0,
    own_loaded = {},            -- own atlas path -> true once handled in this VM
    own_resident = {},          -- own atlas path -> true when the framework held it, ready, before this VM needed it
    own_resident_count = 0,
    own_by_game = nil,
    own_games = {},             -- game texture id -> true when some own atlas serves it
    own_of_sprite = {},         -- [layer][atlas][sprite] -> own atlas path, or false: the framework's answers, kept per VM
    own_count = 0,              -- own atlases this VM loaded itself
    own_pinned = 0,             -- of those, the ones the framework took its reference on
    own_pinned_reported = 0,
    own_copies_reported = 0,
    ATLAS_CHECK = VRFW.commands.VRFW_SPRITE_ATLAS_CHECK,   -- CMND_VRFW_SPRITE_ATLAS_CHECK(crc, menu, sprite): tells a served atlas no menu loaded
    atlas_checked = {},         -- atlas crc -> true once a failed sprite call on it was asked about
  }
  --- Internal: State of the image spill: moves menu image atlases to a second holder when the first is full.
  VRFW.image_spill = S

  --- Internal: the framework's own reference on own atlas `path` (CMND_VRFW_TEXTURE_PIN): with `take` it is taken when
  --- a menu holds the atlas's texture record. Answers 0 (not held), 1 (held, ready to draw) or 2 (held, still loading).
  function S.pin(path, take)
    return tonumber(VRFW.host.command(S.PIN, VRFW.crc32(path), take and 1 or 0, path)) or S.PIN_NONE
  end

  --- Internal: the S.pin answer (no reference taken) of every path of list `paths`, in one command: { [path] = answer }.
  function S.pin_states(paths)
    local states = {}
    if #paths == 0 then return states end
    local digits = VRFW.host.command(S.PIN_STATES, table.concat(paths, "\n"))
    if type(digits) ~= "string" then return states end
    for i, path in ipairs(paths) do
      states[path] = tonumber(digits:sub(i, i)) or S.PIN_NONE
    end
    return states
  end

  local function unsigned(v)
    if type(v) == "number" and v < 0 then return v + 4294967296 end
    return v
  end

  local function read_atlases()
    --- Internal: atlases read from the spill command, by index.
    S.atlases = {}
    local ok, n = pcall(funcLuaCommand, S.ATLASES, 0)
    if ok and type(n) == "number" then
      for i = 1, n do
        local o, id = pcall(funcLuaCommand, S.ATLASES, i)
        if o and type(id) == "number" then S.atlases[unsigned(id)] = true end
      end
    end
    --- Internal: True when at least one atlas is registered for the spill.
    S.any = next(S.atlases) ~= nil
  end

  -- The table of `key` in `t`, made at its first use.
  local function sub(t, key)
    local row = t[key]
    if row == nil then row = {} t[key] = row end
    return row
  end

  local function find(tex, spr)
    local row = sub(S.found, unsigned(tex))
    local s = unsigned(spr)
    local hit = row[s]
    if hit == nil then
      local ok, id, path = pcall(funcLuaCommand, S.FIND, tex, spr)
      hit = (ok and type(id) == "number" and type(path) == "string") and { id = unsigned(id), path = path } or false
      row[s] = hit
    end
    return hit
  end

  -- A box (layer instance) whose sprite waits for its atlas is kept hidden until the sprite is applied: the game draws
  -- the sprite-less quad (a white box) or its missing-sprite mark meanwhile (owner 2026-12-05, the player page's move
  -- badges and panel art on its first frames). The scripts keep owning the box's visibility: what they set while it is
  -- held is kept and applied once its last waiting sprite is in.
  local function box_of(layer, inst)
    if type(layer) == "string" then layer = VRFW.crc32(layer) end
    local row = sub(S.boxes, unsigned(layer))
    local index = tonumber(inst) or 0
    local box = row[index]
    if box == nil then
      box = { set = nil, waiting = 0, shown = nil }
      row[index] = box
    end
    return box
  end

  -- What the scripts want box `box` to show once held no more: their last visibility on it, else the engine's answer
  -- for an open instance, else shown (no script hid it).
  local function wanted_shown(real, box, layer, inst)
    if box.set ~= nil then return box.set end
    if real(S.IS_OPEN, layer, inst) == true then return real(S.IS_VISIBLE, layer, inst) == true end
    return true
  end

  -- Holds the box of a sprite call that waits; answers the box.
  local function hold(real, layer, inst)
    local box = box_of(layer, inst)
    if box.waiting == 0 then
      box.shown = wanted_shown(real, box, layer, inst)
      if box.shown then real(S.VISIBLE, layer, inst, false) end
    end
    box.waiting = box.waiting + 1
    return box
  end

  -- One waiting sprite call of a held box is done (applied or replaced): the last one gives the box back its visibility.
  local function release(real, w)
    local box = w.box
    box.waiting = box.waiting - 1
    if box.waiting > 0 then return end
    if box.shown then real(S.VISIBLE, w.layer, w.inst, true) end
  end

  -- Sets (entry) or clears (nil) the waiting sprite call of place (`layer`, `slot`, `inst`).
  local function set_pending(real, entry, layer, slot, inst)
    if entry == nil and next(S.pending) == nil then return end   -- nothing waits: most sprite calls
    local key = tostring(layer) .. " " .. tostring(slot) .. " " .. tostring(inst)
    local old = S.pending[key]
    if entry ~= nil then
      entry.box, entry.layer, entry.inst = hold(real, layer, inst), layer, inst
    end
    S.pending[key] = entry
    if old ~= nil then release(real, old) end
  end

  -- A visibility a script sets: kept as the box's wanted state; a held box stays hidden until its sprite is in.
  local function set_visible(real, ...)
    local _, layer, inst, on = ...
    if layer == nil then return real(...) end
    local box = box_of(layer, inst)
    box.set = on == true
    if box.waiting > 0 then
      box.shown = on == true
      if on == true then return nil end
    end
    return real(...)
  end

  -- The sprite calls that waited for atlas `path`, made again now that it is in; their boxes show again.
  local function replay(real, path)
    for key, w in pairs(S.pending) do
      if w.path == path then
        S.pending[key] = nil
        pcall(real, table.unpack(w.args, 1, w.args.n))
        release(real, w)
      end
    end
  end

  -- Loads atlas `path` in this VM once (VRFW.paint.texture); the sprite calls waiting for it are made again when it is in.
  -- The load goes to the game's own command under this wrapper: through the wrapper it would start the spill's own
  -- handling again (a second walk of the own atlas list that rebuilds S.own_by_game while the first walk runs).
  -- An own atlas (`own`) is pinned right after its load and waited for until it is ready to draw; with `held` the
  -- framework holds it already (still loading): this VM sends no load, it only waits.
  local function ask_atlas(real, path, own, held)
    local request = function(load_path)
      pcall(real, S.LOAD_TEX, load_path)
      if own and S.pin(load_path, true) ~= S.PIN_NONE then S.own_pinned = S.own_pinned + 1 end
    end
    if held then request = function() end end
    VRFW.paint.texture(path, "VRFW.image_spill", function() replay(real, path) end, request, own and S.PENDING or nil)
  end

  -- The atlas `path` a sprite call must wait for: nil once it is in.
  local function wait_for(path)
    if VRFW.paint.texture_in(path) then return nil end
    return path
  end

  local function load(real, hit, why)
    if S.loaded[hit.path] then return end
    S.loaded[hit.path] = true
    ask_atlas(real, hit.path)
    pcall(funcLuaCommand, S.LOG, "VRFW image spill: loading " .. hit.path .. " (" .. why .. ")")
  end

  -- Loads own atlas `path` here unless the framework holds it already; answers the path a sprite must wait for, or nil.
  -- `known`: the framework's pin answer for it read this moment (S.pin_states), else it is asked here.
  local function load_own_atlas(real, path, known)
    if not S.own_loaded[path] then
      S.own_loaded[path] = true
      local held = known or S.pin(path, false)
      if held == S.PIN_READY then
        S.own_resident[path] = true
        S.own_resident_count = S.own_resident_count + 1
      elseif held ~= S.PIN_NONE then
        -- held by the framework but still loading (another menu asked it this frame or the last): a sprite set now
        -- would stay blank (the setter skips a record that is not ready), so it waits like a load of its own
        S.own_resident_count = S.own_resident_count + 1
        ask_atlas(real, path, true, true)
      else
        ask_atlas(real, path, true)
        S.own_count = S.own_count + 1
      end
    end
    if S.own_resident[path] then return nil end   -- resident and ready before this menu: nothing to load or wait for
    return wait_for(path)
  end

  -- Tells the framework what this VM loaded since its last report: own atlases the framework took its reference on
  -- (info line), and copies it could not hold (the menu texture list's danger signal, a warning).
  local function report_own()
    local name = tostring(_ENV.__menuObjName or "?")
    local pinned = S.own_pinned - S.own_pinned_reported
    if pinned > 0 then
      S.own_pinned_reported = S.own_pinned
      pcall(funcLuaCommand, S.OWN_ATLASES, S.OWN_PINNED, pinned, name)
    end
    local copies = S.own_count - S.own_pinned
    if copies > S.own_copies_reported then
      pcall(funcLuaCommand, S.OWN_ATLASES, S.OWN_COPIES, copies - S.own_copies_reported, name)
      S.own_copies_reported = copies
    end
  end

  local function load_own_for(real, game)
    local list = S.own_by_game[game]
    if list == nil then return nil end
    S.own_by_game[game] = nil
    local wait = nil
    for _, own in ipairs(list) do
      wait = load_own_atlas(real, own) or wait
    end
    report_own()
    return wait
  end

  -- The number of a name or crc argument (a path or name is hashed like the game does).
  local function id_of(v)
    if type(v) == "string" then return unsigned(VRFW.crc32(v)) end
    return unsigned(v)
  end

  -- The own atlas that sprite `sprite` of game atlas `game` on layer `layer` is redirected to (the framework's redirect
  -- rows, the layer's own rows first), or nil.
  local function own_atlas_of(layer, game, sprite)
    local row = sub(sub(S.own_of_sprite, layer), game)
    local own = row[sprite]
    if own == nil then
      local v = VRFW.host.command(S.OWN_ATLASES, S.OWN_OF_SPRITE, layer, game, sprite)
      own = type(v) == "string" and v or false
      row[sprite] = own
    end
    return own or nil
  end

  local function own_ask(...)
    local v = VRFW.host.command(S.OWN_ATLASES, ...)
    if v == nil then return nil, false end
    return v, true
  end

  -- Asks for the own atlases in menu object `menu` (this VM's __menuObjPtr): false when it cannot be asked now.
  local function load_own(real, menu)
    if menu == nil then return false end
    --- Internal: image ids the game itself holds in this menu.
    S.own_by_game = {}
    -- every own atlas in one answer: a line "<path>\t<game texture id>,<game texture id>,..." each
    local text, answered = own_ask(S.OWN_WHOLE_LIST)
    if not answered then return false end
    if type(text) ~= "string" then return true end   -- a failure answer: the command has no list
    local rows = {}
    for line in text:gmatch("[^\n]+") do
      local path, ids = line:match("^([^\t]+)\t?(.*)$")
      if path then rows[#rows + 1] = { path = path, ids = ids } end
    end
    local paths = {}
    for i, row in ipairs(rows) do paths[i] = row.path end
    -- the framework's pin of every own atlas in one command: one it holds ready needs no held check, load nor pin here
    local states = S.pin_states(paths)
    for _, row in ipairs(rows) do
      local path, state = row.path, states[row.path]
      local games, now = {}, state == S.PIN_READY
      for digits in row.ids:gmatch("-?%d+") do
        local id = unsigned(tonumber(digits))
        if id ~= 0 then
          games[#games + 1] = id
          S.own_games[id] = true
          if not now and VRFW.paint.held(id) then now = true end
        end
      end
      if now or #games == 0 then
        load_own_atlas(real, path, state)
      else
        for _, id in ipairs(games) do
          local list = S.own_by_game[id]
          if list == nil then
            list = {}
            S.own_by_game[id] = list
          end
          list[#list + 1] = path
        end
      end
    end
    report_own()
    if S.own_count > 0 then
      pcall(funcLuaCommand, VRFW.commands.VRFW_LOG_DEBUG, string.format("VRFW sprite redirect: menu %s: %d of %d own atlas(es) loaded here (%d now held by the framework), %d resident already",
        tostring(_ENV.__menuObjName or "?"), S.own_count, #rows, S.own_pinned, S.own_resident_count))
    end
    return true
  end

  -- Asks once for menu object `menu`; a try with a menu object that the framework does not answer counts, and the
  -- last one gives up with a log line.
  local OWN_TRIES = 4
  local function ask_own(real, menu)
    if load_own(real, menu) then
      S.own_asked = true
    elseif menu ~= nil then
      S.own_tries = S.own_tries + 1
      if S.own_tries >= OWN_TRIES then
        S.own_asked = true
        pcall(funcLuaCommand, S.LOG, string.format("VRFW sprite redirect: %s: own atlases not asked after %d tries (the framework did not answer)",
          tostring(_ENV.__menuObjName or "?"), S.own_tries))
      end
    end
  end

  -- A sprite call that answered false on an atlas a mod serves and no menu loaded is told by the framework, once per
  -- atlas and menu (CMND_VRFW_SPRITE_ATLAS_CHECK): such a quad keeps its object's own sprite and nothing else says so.
  -- Only failed calls ask, once per atlas and VM.
  local function check_atlas(tex, spr, ok, ...)
    if ok == false and tex ~= nil then
      local id = type(tex) == "string" and VRFW.crc32(tex) or unsigned(tex)
      if type(id) == "number" and not S.atlas_checked[id] then
        S.atlas_checked[id] = true
        pcall(funcLuaCommand, S.ATLAS_CHECK, id, tostring(_ENV.__menuObjName or "?"), tostring(spr))
      end
    end
    return ok, ...
  end

  local function make(real)
    local function load_game_atlas(path, ...)
      if S.atlases == nil then read_atlases() end
      if not S.any then
        return real(...)
      end
      local list = S.by_path[path]
      if list == nil then
        list = {}
        local ok, n = pcall(funcLuaCommand, S.SIBLINGS, path, 0)
        if ok and type(n) == "number" then
          for i = 1, n do
            local o, p, id = pcall(funcLuaCommand, S.SIBLINGS, path, i)
            if o and type(p) == "string" and type(id) == "number" then list[#list + 1] = { id = unsigned(id), path = p } end
          end
        end
        S.by_path[path] = list
      end
      local r = table.pack(real(...))
      for _, sib in ipairs(list) do load(real, sib, "with " .. path) end
      return table.unpack(r, 1, r.n)
    end

    local function handle(...)
      local cmd = ...
      if cmd == S.SET_SPRITE then
        local _, layer, tex, spr, slot, _, inst = ...
        set_pending(real, nil, layer, slot, inst)   -- a newer sprite for the same place
        local game = tex ~= nil and id_of(tex) or nil
        if game ~= nil and spr ~= nil and layer ~= nil and S.own_games[game] then
          if S.own_by_game ~= nil then load_own_for(real, game) end
          -- the call waits on the atlas that holds this sprite, found through the redirect
          local own = own_atlas_of(id_of(layer), game, id_of(spr))
          local wait = own and load_own_atlas(real, own) or nil
          if wait ~= nil then
            set_pending(real, { path = wait, args = table.pack(...) }, layer, slot, inst)
          end
        end
        if S.atlases == nil then read_atlases() end
        if S.any then
          if tex ~= nil and spr ~= nil and (type(tex) == "string" or S.atlases[unsigned(tex)]) then
            local hit = find(tex, spr)
            if hit then
              local args = table.pack(...)
              args[3] = hit.id
              load(real, hit, "sprite " .. tostring(spr))
              local wait = wait_for(hit.path)
              set_pending(real, wait and { path = wait, args = args } or nil, layer, slot, inst)
              return real(table.unpack(args, 1, args.n))
            end
          end
        end
        return check_atlas(tex, spr, real(...))
      elseif cmd == S.VISIBLE then
        return set_visible(real, ...)
      elseif cmd == S.LOAD_TEX then
        local _, path = ...
        if type(path) == "string" then
          if S.own_by_game == nil or next(S.own_by_game) == nil then
            return load_game_atlas(path, ...)
          end
          local r = table.pack(load_game_atlas(path, ...))
          load_own_for(real, unsigned(VRFW.crc32(path)))
          return table.unpack(r, 1, r.n)
        end
      end
      return real(...)
    end

    return function(...)
      if not S.own_asked and (S.own_tries == 0 or (...) == S.LOAD_TEX) then
        local r = table.pack(handle(...))
        ask_own(real, _ENV.__menuObjPtr)
        return table.unpack(r, 1, r.n)
      end
      return handle(...)
    end
  end

  local current = rawget(_ENV, "funcLuaMenuCommand")
  if type(current) == "function" then
    --- Internal: true once funcLuaMenuCommand is wrapped for the spill.
    S.hooked = true
    rawset(_ENV, "funcLuaMenuCommand", make(current))
  else
    local okm, meta = pcall(getmetatable, _ENV)
    if okm and (meta == nil or type(meta) == "table") then
      if meta == nil then
        meta = {}
        if not pcall(setmetatable, _ENV, meta) then meta = nil end
      end
      if meta ~= nil then
        local previous = meta.__newindex
        meta.__newindex = function(globals, k, v)
          if previous == nil then
            rawset(globals, k, v)
          elseif type(previous) == "function" then
            previous(globals, k, v)
          else
            previous[k] = v
          end
          if k == "funcLuaMenuCommand" and type(v) == "function" and not S.hooked then
            local stored = rawget(globals, k)
            if type(stored) == "function" then
              S.hooked = true
              rawset(globals, k, make(stored))
            end
          end
        end
      end
    end
  end
end
