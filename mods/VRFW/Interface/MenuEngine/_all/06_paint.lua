-- lua_patch.scope: every (installs the layer instance setup, open and close events every menu script paints through)

-- VRFW.paint: the one way UI is painted (docs/framework/paint.md). A paint is a function drawn on one layer instance;
-- it runs once when that instance is ready and again only when the engine resets the instance (its next setup), so a
-- painted sprite, text or visibility is right on the first frame the instance shows and is never applied again.
-- Ready = the instance's setup (OnSetupLayer) ran since it opened, or it opened again after a close with no setup between
-- (a menu shown again after a child menu: P.open). The engine calls a script's OnSetupLayer for every
-- instance it opens or a script opens with CMND_OPEN_LAYER (retail announce_log opens cmn01_07_sprit_icon that way and
-- hides it in its OnSetupLayer), and the setup puts the layout's defaults back: anything drawn before it is lost.
-- The engine looks the callback up by name at every call (v7.2.1: lua_getglobal + type check, 0x1790A50, from the
-- setup dispatch 0x10D3380), so this file defines OnSetupLayer, OnOpenLayer and OnCloseLayer in a script that has none.
-- A texture file, or the textures asked on one instance, is waited for once by the framework on the game's main frame
-- (paint_wait.rs); no Lua runs until it is in, and the framework then calls VRFW.paint.arrived in the waiting script.
-- The library only defines at load: the setup, open and close events are wired when the menu's host settles (VRFW.host_queue),
-- after every patch file ran and before the engine calls any of the script's callbacks.
VRFW = VRFW or {}
if VRFW.paint == nil then
  local P = {
    set_up = {},    -- Layer -> instance -> true, from the instance's setup to its close.
    paints = {},    -- Layer -> instance -> {ids = {id...}, fns = {id -> fn}}: the paints of each instance.
    textures = {},  -- Texture crc -> true once the texture has loaded, or {ids, fns, path} while its wait runs.
    loads = {},     -- Layer -> instance -> {ids, fns} while the wait for the textures asked on that instance runs.
  }
  -- The every-setup paints of VRFW.paint.every, as {id, setup} in the order they were added.
  local providers = {}
  --- VRFW.paint: paints a layer instance once it is ready and a texture once it is in. Safe at load.
  VRFW.paint = P

  local log = nil

  --- Internal: writes one VRFW.paint log line per key (a warning, or a fact worth one line); the logger is made at the first one, inside a callback.
  local function warn_once(key, ...)
    log = log or VRFW.logger.new("VRFW.paint")
    log.once(key, ...)
  end

  --- Internal: the one line of the session for a fact every menu repeats (its first case), each case at debug level.
  local function note_in_session(key, ...)
    log = log or VRFW.logger.new("VRFW.paint")
    if not log.once_in_session(key, ...) then
      log.debug(...)
    end
  end

  local function slot_of(t, layer, inst, make)
    local by_inst = t[layer]
    if by_inst == nil then
      if not make then
        return nil
      end
      by_inst = {}
      t[layer] = by_inst
    end
    local slot = by_inst[inst]
    if slot == nil and make then
      slot = {ids = {}, fns = {}}
      by_inst[inst] = slot
    end
    return slot
  end

  local function keep(list, id, fn)
    if list.fns[id] == nil then
      list.ids[#list.ids + 1] = id
    end
    list.fns[id] = fn
  end

  local function drop(list, id)
    if list.fns[id] == nil then
      return
    end
    list.fns[id] = nil
    for i, kept in ipairs(list.ids) do
      if kept == id then
        table.remove(list.ids, i)
        break
      end
    end
  end

  -- Paint ids whose failure was reported in this menu.
  local failed = {}

  --- Internal: runs one paint; a failure is a warning (loader.log + issues.log: the player sees a broken screen), once per paint id.
  local function run_one(id, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok and not failed[id] then
      failed[id] = true
      log = log or VRFW.logger.new("VRFW.paint")
      log.warn("paint failed", tostring(id), tostring(err))
    end
  end

  --- VRFW.paint.ready(layer, inst): true while instance `inst` of `layer` is set up (its setup ran since it opened, or it opened again after a close with no setup between: a menu shown again after a child menu). Safe at load.
  function P.ready(layer, inst)
    local by_inst = P.set_up[layer]
    return by_inst ~= nil and by_inst[inst or 0] == true
  end

  --- VRFW.paint.on(layer, inst, id, fn): fn(layer, inst) paints instance `inst` of `layer`: now when it is ready, else at its setup, and again after every later setup until VRFW.paint.off; a new fn under the same id replaces the old one. Call only from OnInit, Step or another callback.
  function P.on(layer, inst, id, fn)
    inst = inst or 0
    keep(slot_of(P.paints, layer, inst, true), id, fn)
    if P.ready(layer, inst) then
      run_one(id, fn, layer, inst)
    end
  end

  --- VRFW.paint.off(layer, inst, id): drops paint `id` of instance `inst` of `layer` (what it drew stays). Safe at load.
  function P.off(layer, inst, id)
    local list = slot_of(P.paints, layer, inst or 0, false)
    if list ~= nil then
      drop(list, id)
    end
  end

  --- Internal: runs every paint of an instance in the order they were added.
  function P.run(layer, inst)
    local list = slot_of(P.paints, layer, inst, false)
    if list == nil then
      return
    end
    local ids = {table.unpack(list.ids)}
    for _, id in ipairs(ids) do
      local fn = list.fns[id]
      if fn ~= nil then
        run_one(id, fn, layer, inst)
      end
    end
  end

  --- VRFW.paint.every(id, fn): fn(layer, inst) runs at the setup of every layer instance of this script, before the instance's own paints; for a paint whose instances the engine opens by itself (a layout child opened with its row). A new fn under the same id replaces the old one. Graft text that can run before this library (an include's child chunk, a block appended to a menu script) registers through library/vrfw_paint_every.lua, which calls this function now or once the host settles. Safe at load.
  function P.every(id, fn)
    for _, provider in ipairs(providers) do
      if provider.id == id then
        provider.setup = fn
        return
      end
    end
    providers[#providers + 1] = {id = id, setup = fn}
  end

  --- Internal: the setup of an instance: it is ready, the every-setup paints run, then its own paints.
  function P.setup(layer, inst)
    inst = inst or 0
    local by_inst = P.set_up[layer]
    if by_inst == nil then
      by_inst = {}
      P.set_up[layer] = by_inst
    end
    by_inst[inst] = true
    for _, provider in ipairs(providers) do
      run_one(provider.id, provider.setup, layer, inst)
    end
    P.run(layer, inst)
  end

  --- VRFW.paint.again(layer, inst): runs the paints of instance `inst` of `layer` now when it is ready (after what they draw changed: a new claim, a new value). Call only from OnInit, Step or another callback.
  function P.again(layer, inst)
    inst = inst or 0
    if not P.ready(layer, inst) then
      return
    end
    for _, provider in ipairs(providers) do
      run_one(provider.id, provider.setup, layer, inst)
    end
    P.run(layer, inst)
  end

  --- Internal: the close of an instance: it is not ready until its next setup or until it opens again without one
  --- (P.open; its paints stay for either) and what it waited for is dropped.
  function P.close(layer, inst)
    inst = inst or 0
    local by_inst = P.set_up[layer]
    if by_inst ~= nil and by_inst[inst] == true then
      by_inst[inst] = false     -- set up once, closed since: an open with no setup before it shows it again (P.open)
    end
    local loads = P.loads[layer]
    if loads ~= nil then
      loads[inst] = nil
    end
  end

  --- Internal: the open of an instance. An instance closed since its last setup that opens with no new setup is the
  --- same instance shown again with what it held: a menu hidden and stopped under a child menu
  --- (VRFW.commands.MENU_HIDE_SUSPEND) loses its instances' readiness there, and they show again at its
  --- MENU_SHOW_RESUME with no setup (owner log 2026-11-25: after a pick the skill board's move row kept its old move,
  --- with the board's data and move window already new, until the screen was left; the log names the first layer
  --- this happens to in the session, the debug level each one). It is ready again and its paints run, so what a script painted while it was covered (a row
  --- refilled after the child menu closed) shows. An instance that opens before its first setup is left to that setup.
  function P.open(layer, inst)
    inst = inst or 0
    local by_inst = P.set_up[layer]
    if by_inst == nil or by_inst[inst] ~= false then
      return
    end
    by_inst[inst] = true
    -- every menu under a child menu does this (314 lines in the owner's log of 2026-11-26): one line in the session
    note_in_session("shown again", "instance shown again without a setup: its paints run (first one; the rest at debug level)",
      tostring(layer), tostring(inst))
    P.again(layer, inst)
  end

  local function texture_crc(texture)
    if type(texture) == "string" then
      return VRFW.crc32(texture)
    end
    return texture
  end

  local function texture_loading(crc)
    return VRFW.host.command(VRFW.commands.TEXTURE_LOADING, crc) == true
  end

  --- VRFW.paint.held(texture): true when the game holds texture `texture` (a path or its crc) in this menu, loaded or still loading. Safe at load.
  function P.held(texture)
    return VRFW.host.command(VRFW.commands.TEXTURE_LOADING, texture_crc(texture)) ~= nil
  end

  local function settle_frames()
    local value = VRFW.host.command(VRFW.commands.VRFW_CONFIG_GET, "VRFW", "paint.texture_settle_frames")
    return tonumber(value) or 0
  end

  --- VRFW.paint.texture(path, id, fn[, request]): loads texture file `path` once and runs fn(path) when it is in: now when it already is, else once from the framework's texture wait (no Lua runs meanwhile); a new fn under the same id replaces the old one. request(path), when given, sends the load instead of VRFW.host.menu_command (the image spill, which wraps that command, sends its own loads to the game's command under its wrapper). Answers true when it ran now. Call only from OnInit, Step or another callback.
  function P.texture(path, id, fn, request)
    if type(path) ~= "string" then
      warn_once("texture " .. tostring(path), "not a texture path", tostring(path))
      return false
    end
    local crc = texture_crc(path)
    local state = P.textures[crc]
    if state == true then
      run_one(id, fn, path)
      return true
    end
    if state == nil then
      if request ~= nil then
        request(path)
      else
        VRFW.host.menu_command(VRFW.commands.LOAD_MENU_RES_TEXTURE, path)
      end
      state = {ids = {}, fns = {}, path = path}
      P.textures[crc] = state
      if VRFW.host.command(VRFW.commands.VRFW_PAINT_TEXTURE_WAIT, crc, VRFW.commands.TEXTURE_LOADING, settle_frames()) ~= true then
        warn_once("wait " .. path, "texture wait refused", path)
      end
    end
    keep(state, id, fn)
    return false
  end

  --- VRFW.paint.texture_in(path): true once texture file `path` came in through VRFW.paint.texture. Safe at load.
  function P.texture_in(path)
    return P.textures[texture_crc(path)] == true
  end

  --- Internal: the framework's texture wait ended: the texture is in and its paints run once.
  function P.texture_arrived(crc)
    local state = P.textures[crc]
    P.textures[crc] = true
    if type(state) ~= "table" then
      return
    end
    if texture_loading(crc) then
      warn_once("late " .. state.path, "texture reported in while still loading", state.path)
    end
    for _, id in ipairs(state.ids) do
      run_one(id, state.fns[id], state.path)
    end
  end

  --- VRFW.paint.loaded(layer, inst, id, fn): fn(layer, inst) runs once the textures asked on set-up instance `inst` of `layer` so far (an emblem, a face, a sprite of an atlas not in yet) are in, from the framework's instance wait (no Lua runs meanwhile); for a part held hidden until its picture is applied. A new fn under the same id replaces the old one; asking again restarts the wait; the instance's close drops it. Answers false when the instance is not set up. Call only from OnInit, Step or another callback.
  function P.loaded(layer, inst, id, fn)
    inst = inst or 0
    if not P.ready(layer, inst) then
      return false
    end
    keep(slot_of(P.loads, layer, inst, true), id, fn)
    if VRFW.host.command(VRFW.commands.VRFW_PAINT_INSTANCE_WAIT, layer, inst, VRFW.commands.LAYER_TEXTURE_LOADING,
        settle_frames()) ~= true then
      warn_once("instance wait " .. tostring(id), "instance wait refused", tostring(id))
    end
    return true
  end

  --- VRFW.paint.unload(layer, inst, id): drops wait `id` of instance `inst` of `layer` (its fn does not run). Safe at load.
  function P.unload(layer, inst, id)
    local list = slot_of(P.loads, layer, inst or 0, false)
    if list ~= nil then
      drop(list, id)
    end
  end

  --- Internal: the framework's instance wait ended: the textures asked on the instance are in and its waits run once.
  function P.instance_arrived(layer, inst)
    local loads = P.loads[layer]
    local list = loads ~= nil and loads[inst] or nil
    if list == nil then
      return
    end
    loads[inst] = nil
    for _, id in ipairs(list.ids) do
      run_one(id, list.fns[id], layer, inst)
    end
  end

  --- Internal: called by the framework in this script's state once what VRFW.paint waits for has loaded: (crc) a texture file of VRFW.paint.texture, or (layer, instance) the textures asked on an instance of VRFW.paint.loaded.
  function P.arrived(crc_or_layer, inst)
    if inst == nil then
      P.texture_arrived(crc_or_layer)
    else
      P.instance_arrived(crc_or_layer, inst)
    end
  end

  -- Wraps the script's OnSetupLayer, OnOpenLayer and OnCloseLayer (made when the script has none) so that every
  -- instance setup marks the instance ready and runs its paints, an instance shown again without a setup (P.open) is
  -- ready again before the script's own open runs, and every close drops the instance's pending waits.
  local function install_layer_events()
    VRFW.host.wrap_once("OnSetupLayer", "VRFW.paint", function(game_setup, layer, inst, ...)
      local r = table.pack(game_setup(layer, inst, ...))
      P.setup(layer, inst)
      return table.unpack(r, 1, r.n)
    end, {create = true})

    VRFW.host.wrap_once("OnOpenLayer", "VRFW.paint", function(game_open, layer, inst, ...)
      P.open(layer, inst)
      return game_open(layer, inst, ...)
    end, {create = true})

    VRFW.host.wrap_once("OnCloseLayer", "VRFW.paint", function(game_close, layer, inst, ...)
      P.close(layer, inst)
      return game_close(layer, inst, ...)
    end, {create = true})
  end

  VRFW.host_queue = VRFW.host_queue or {}
  table.insert(VRFW.host_queue, {"call", install_layer_events})
end
