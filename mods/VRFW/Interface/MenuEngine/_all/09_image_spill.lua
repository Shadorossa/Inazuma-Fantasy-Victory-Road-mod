-- lua_patch.scope: every (replaces funcLuaMenuCommand at load)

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
    LOG = VRFW.commands.VRFW_LOG,           -- CMND_VRFW_LOG
    atlases = nil,
    any = false,
    found = {},                 -- [atlas][sprite] -> { id, path } or false
    by_path = {},               -- game atlas path -> { { id, path } of a sibling atlas, ... }
    loaded = {},                -- sibling atlas path -> true once asked to load in this VM
    pending = {},               -- "layer slot instance" -> { path, args }: a sprite call that is sent again once its atlas has loaded.
    hooked = false,
    own_asked = false,
    own_tries = 0,
    own_loaded = {},            -- own atlas path -> true once loaded in this VM
    own_by_game = nil,
    own_count = 0,              -- own atlases this VM loaded itself
    own_shared = 0,
    holder = false,
    shared = false,
  }
  --- Internal: State of the image spill: moves menu image atlases to a second holder when the first is full.
  VRFW.image_spill = S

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

  local function find(tex, spr)
    local t = unsigned(tex)
    local row = S.found[t]
    if row == nil then row = {} S.found[t] = row end
    local s = unsigned(spr)
    local hit = row[s]
    if hit == nil then
      local ok, id, path = pcall(funcLuaCommand, S.FIND, tex, spr)
      hit = (ok and type(id) == "number" and type(path) == "string") and { id = unsigned(id), path = path } or false
      row[s] = hit
    end
    return hit
  end

  -- The sprite calls that waited for atlas `path`, made again now that it is in.
  local function replay(real, path)
    for key, w in pairs(S.pending) do
      if w.path == path then
        S.pending[key] = nil
        pcall(real, table.unpack(w.args, 1, w.args.n))
      end
    end
  end

  -- Loads atlas `path` in this VM once (VRFW.paint.texture); the sprite calls waiting for it are made again when it is in.
  -- The load goes to the game's own command under this wrapper: through the wrapper it would start the spill's own
  -- handling again (a second walk of the own atlas list that rebuilds S.own_by_game while the first walk runs).
  local function ask_atlas(real, path)
    VRFW.paint.texture(path, "VRFW.image_spill", function() replay(real, path) end, function(load_path)
      pcall(real, S.LOAD_TEX, load_path)
    end)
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

  -- Loads own atlas `path` here, or counts it taken from a holder; answers the path a sprite must wait for, or nil.
  local function load_own_atlas(real, path)
    if not S.own_loaded[path] then
      S.own_loaded[path] = true
      if S.shared then
        S.own_shared = S.own_shared + 1
      else
        ask_atlas(real, path)
        S.own_count = S.own_count + 1
      end
    end
    if S.shared then return nil end   -- a holder's atlas: this VM never loads it, so it waits for nothing here
    return wait_for(path)
  end

  local function load_own_for(real, game)
    local list = S.own_by_game[game]
    if list == nil then return nil end
    S.own_by_game[game] = nil
    local wait = nil
    for _, own in ipairs(list) do
      wait = load_own_atlas(real, own) or wait
    end
    return wait
  end

  local function own_ask(...)
    local v = VRFW.host.command(S.OWN_ATLASES, ...)
    if v == nil then return nil, false end
    return v, true
  end

  local function load_own(real)
    if _ENV.__menuObjPtr == nil then return false end
    --- Internal: image ids the game itself holds in this menu.
    S.own_by_game = {}
    -- every own atlas in one answer: a line "<path>\t<game texture id>,<game texture id>,..." each
    local text, answered = own_ask(S.OWN_WHOLE_LIST)
    if not answered then return false end
    if type(text) ~= "string" then return true end   -- a failure answer: the command has no list
    local on, aon = own_ask(-1, 0)
    if not aon then return false end
    --- Internal: true when a second holder also takes the shared images.
    S.shared = on == true   -- a second holder takes them from the first one too
    local n = 0
    for line in text:gmatch("[^\n]+") do
      local path, ids = line:match("^([^\t]+)\t?(.*)$")
      if path then
        n = n + 1
        if S.holder or S.shared then
          load_own_atlas(real, path)
        else
          local games, now = {}, false
          for digits in ids:gmatch("-?%d+") do
            local id = unsigned(tonumber(digits))
            if id ~= 0 then
              games[#games + 1] = id
              if not now and VRFW.paint.held(id) then now = true end
            end
          end
          if now or #games == 0 then
            load_own_atlas(real, path)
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
      end
    end
    if S.holder and not S.shared and n > 0 then pcall(funcLuaCommand, S.OWN_ATLASES, -1, 1) end
    -- one line per holder menu, and per other menu that had to load own atlases itself
    if S.holder or S.own_count > 0 then
      pcall(funcLuaCommand, 3626744379 --[[CMND_VRFW_LOG_DEBUG]], string.format("VRFW sprite redirect: %s %s: %d of %d own atlas(es) loaded here, %d taken from a holder",
        S.holder and "holder" or "menu", tostring(type(S.holder) == "string" and S.holder or _ENV.__menuObjName or "?"),
        S.own_count, n, S.own_shared))
    end
    return true
  end

  local OWN_TRIES = 4
  local function ask_own(real)
    if load_own(real) then
      S.own_asked = true
    elseif _ENV.__menuObjPtr ~= nil then
      S.own_tries = S.own_tries + 1
      if S.own_tries >= OWN_TRIES then
        S.own_asked = true
        pcall(funcLuaCommand, S.LOG, string.format("VRFW sprite redirect: %s: own atlases not asked: the scripts were busy %d time(s)",
          tostring(_ENV.__menuObjName or "?"), S.own_tries))
      end
    end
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
        local key = tostring(layer) .. " " .. tostring(slot) .. " " .. tostring(inst)
        S.pending[key] = nil   -- a newer sprite for the same place
        if tex ~= nil and S.own_by_game ~= nil and next(S.own_by_game) ~= nil then
          local game = type(tex) == "string" and unsigned(VRFW.crc32(tex)) or unsigned(tex)
          local wait = load_own_for(real, game)
          if wait ~= nil then
            S.pending[key] = { path = wait, args = table.pack(...) }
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
              S.pending[key] = wait and { path = wait, args = args } or nil
              return real(table.unpack(args, 1, args.n))
            end
          end
        end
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
        ask_own(real)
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
