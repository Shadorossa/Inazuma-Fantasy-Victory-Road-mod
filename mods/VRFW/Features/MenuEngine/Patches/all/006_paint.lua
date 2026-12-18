-- lua_patch.scope: menus (installs the layer instance setup, open and close events every menu script paints through)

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
    set_up = {},    -- Layer -> instance -> true from its setup to its close, then false; REOPENED: open again with no setup so far.
    paints = {},    -- Layer -> instance -> {ids = {id...}, fns = {id -> fn}}: the paints of each instance.
    textures = {},  -- Texture crc -> true once the texture has loaded, or {ids, fns, path} while its wait runs.
    loads = {},     -- Layer -> instance -> {ids, fns} while the wait for the textures asked on that instance runs.
    hidden_layers = {},  -- Layer -> true: its screen opens it (layer group), each instance hidden at setup unless shown.
    shows = {},     -- Layer -> instance -> true while VRFW.paint.show has that instance of a hidden layer shown.
    unshown = {},   -- Layer -> instance -> true: its shown state is to be applied when it is ready again (P.open).
    stale = {},     -- Layer -> instance -> true: paints added or asked again while the instance was closed since its setup.
    overlay_layers = {},  -- The VRFW.paint.overlay layers of the VM, in declaration order (crcs, each once).
  }
  -- The every-setup paints of VRFW.paint.every, as {id, setup} in the order they were added.
  local providers = {}
  -- The paints of VRFW.paint.before_setup, as {id, fn} in the order they were added.
  local firsts = {}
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

  --- Internal: runs one paint; a failure is a warning (an `[issues]` line in loader.log: the player sees a broken screen), once per paint id.
  local function run_one(id, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok and not failed[id] then
      failed[id] = true
      log = log or VRFW.logger.new("VRFW.paint")
      log.warn("paint failed", tostring(id), tostring(err))
    end
  end

  -- The state in P.set_up of an instance that opened again with no setup, until P.ready asks the engine about it.
  local REOPENED = "reopened"

  --- VRFW.paint.ready(layer, inst): true while instance `inst` of `layer` is set up (its setup ran since it opened, or it opened again after a close with no setup between: a menu shown again after a child menu). Safe at load.
  function P.ready(layer, inst)
    inst = inst or 0
    local by_inst = P.set_up[layer]
    if by_inst == nil then
      return false
    end
    if by_inst[inst] == REOPENED then
      by_inst[inst] = VRFW.host.menu_command(VRFW.commands.IS_LOADING_LAYER, layer, inst) ~= true
    end
    return by_inst[inst] == true
  end

  --- Internal: a paint of an instance closed since its setup changed (P.on, P.again): its next open without a setup runs its paints.
  local function mark_stale(layer, inst)
    local by_inst = P.set_up[layer]
    if by_inst == nil or by_inst[inst] ~= false then
      return
    end
    local stale = P.stale[layer]
    if stale == nil then
      stale = {}
      P.stale[layer] = stale
    end
    stale[inst] = true
  end

  --- Internal: true once, when the paints of the instance changed while it was closed (the mark is dropped).
  local function take_stale(layer, inst)
    local stale = P.stale[layer]
    if stale == nil or stale[inst] ~= true then
      return false
    end
    stale[inst] = nil
    return true
  end

  --- VRFW.paint.on(layer, inst, id, fn): fn(layer, inst) paints instance `inst` of `layer`: now when it is ready, else at its setup, and again after every later setup until VRFW.paint.off; a new fn under the same id replaces the old one. Call only from OnInit, Step or another callback.
  function P.on(layer, inst, id, fn)
    inst = inst or 0
    keep(slot_of(P.paints, layer, inst, true), id, fn)
    if P.ready(layer, inst) then
      run_one(id, fn, layer, inst)
    else
      mark_stale(layer, inst)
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

  --- VRFW.paint.before_setup(id, fn): fn(layer, inst) runs at the setup of every layer instance of this script, before the script's own setup, which then draws over it: the first picture of a texture slot a mod's layout adds (one left without a picture closes the game when the instance is drawn). A new fn under the same id replaces the old one. Safe at load.
  function P.before_setup(id, fn)
    for _, first in ipairs(firsts) do
      if first.id == id then
        first.fn = fn
        return
      end
    end
    firsts[#firsts + 1] = {id = id, fn = fn}
  end

  --- VRFW.paint.hidden(layers): the layers of list `layers` (crcs or names) open and close with their screen (their layer group rows keep the default flags) and start hidden: each instance is hidden at its setup unless VRFW.paint.show has it shown. For a part shown on demand that a script would otherwise open by hand (CMND_OPEN_LAYER): an instance opened outside the screen's layer group is outside its close too, and holds the closing screen for ever (docs/framework/paint.md §5). Safe at load.
  function P.hidden(layers)
    for _, layer in ipairs(layers) do
      if type(layer) == "string" then
        layer = VRFW.crc32(layer)
      end
      P.hidden_layers[layer] = true
    end
  end

  --- VRFW.paint.overlay(layers): declares the layers of list `layers` (crcs or names) as this screen's overlays: layers a mod adds to the screen in a layer group other than the screen menu's own (group "common", drawn over the screen), which a whole-menu hide (VRFW.commands.MENU_HIDE) leaves drawn. A screen-wide takeover hides their shown instances with its own layers (BasicQOL's technique preview, docs/framework/paint.md §5.1). Each mod declares the overlays it adds, in a patch of the screen's script. Safe at load.
  function P.overlay(layers)
    for _, layer in ipairs(layers) do
      if type(layer) == "string" then
        layer = VRFW.crc32(layer)
      end
      local known = false
      for _, l in ipairs(P.overlay_layers) do
        if l == layer then known = true break end
      end
      if not known then P.overlay_layers[#P.overlay_layers + 1] = layer end
    end
  end

  --- VRFW.paint.overlays(): the VRFW.paint.overlay layers of this screen (crcs, declaration order). Safe at load.
  function P.overlays()
    return P.overlay_layers
  end

  --- Internal: the instance wait id of a show held until the instance's textures are in.
  local SHOW_WAIT = "VRFW.paint.show"

  --- Internal: shows or hides set-up instance `inst` of `layer`; a show while the instance's textures still load hides
  --- it and shows it once they are in (owner 2026-12-09: nothing on screen until it is loaded), unless hidden meanwhile.
  local function apply_shown(layer, inst, on)
    if on and VRFW.host.menu_command(VRFW.commands.LAYER_TEXTURE_LOADING, layer, inst) == true
        and P.loaded(layer, inst, SHOW_WAIT, function(l, i)
          VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, l, i, P.shown(l, i))
        end) then
      on = false
    elseif not on then
      P.unload(layer, inst, SHOW_WAIT)
    end
    VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, layer, inst, on)
  end

  --- Internal: instance `inst` of `layer` takes its shown state when it is ready again (P.setup, P.open).
  local function mark_unshown(layer, inst)
    local unshown = P.unshown[layer]
    if unshown == nil then
      unshown = {}
      P.unshown[layer] = unshown
    end
    unshown[inst] = true
  end

  --- VRFW.paint.show(layer, inst, on): shows (on true) or hides instance `inst` of a VRFW.paint.hidden layer: now when it is ready and its state changes, else at its setup, and again at every later setup; a show while the instance's textures still load takes effect once they are in. Call only from OnInit, Step or another callback.
  function P.show(layer, inst, on)
    inst = inst or 0
    on = on == true
    local by_inst = P.shows[layer]
    if by_inst == nil then
      by_inst = {}
      P.shows[layer] = by_inst
    end
    if (by_inst[inst] == true) == on then
      return
    end
    by_inst[inst] = on or nil
    if P.ready(layer, inst) then
      apply_shown(layer, inst, on)
    else
      mark_unshown(layer, inst)
    end
  end

  --- Internal: true once, when VRFW.paint.show changed the instance while it was not ready or a show was still held at its close (the mark is dropped).
  local function take_unshown(layer, inst)
    local unshown = P.unshown[layer]
    if unshown == nil or unshown[inst] ~= true then
      return false
    end
    unshown[inst] = nil
    return true
  end

  --- VRFW.paint.shown(layer, inst): true while VRFW.paint.show has instance `inst` of `layer` shown. Safe at load.
  function P.shown(layer, inst)
    local by_inst = P.shows[layer]
    return by_inst ~= nil and by_inst[inst or 0] == true
  end

  --- Internal: the setup of an instance: it is ready, a VRFW.paint.hidden layer's instance takes its shown state, the
  --- every-setup paints run, then its own paints.
  function P.setup(layer, inst)
    inst = inst or 0
    local by_inst = P.set_up[layer]
    if by_inst == nil then
      by_inst = {}
      P.set_up[layer] = by_inst
    end
    by_inst[inst] = true
    take_stale(layer, inst)
    take_unshown(layer, inst)
    if P.hidden_layers[layer] then
      apply_shown(layer, inst, P.shown(layer, inst))
    end
    for _, provider in ipairs(providers) do
      run_one(provider.id, provider.setup, layer, inst)
    end
    P.run(layer, inst)
  end

  --- VRFW.paint.again(layer, inst): runs the paints of instance `inst` of `layer` now when it is ready (after what they draw changed: a new claim, a new value). Call only from OnInit, Step or another callback.
  function P.again(layer, inst)
    inst = inst or 0
    if not P.ready(layer, inst) then
      mark_stale(layer, inst)
      return
    end
    for _, provider in ipairs(providers) do
      run_one(provider.id, provider.setup, layer, inst)
    end
    P.run(layer, inst)
  end

  --- Internal: the close of an instance: it is not ready until its next setup or until it opens again without one
  --- (P.open; its paints stay for either) and what it waited for is dropped. A show held until its textures were in
  --- left it hidden, so it takes its shown state when it is ready again.
  function P.close(layer, inst)
    inst = inst or 0
    local by_inst = P.set_up[layer]
    if by_inst ~= nil and by_inst[inst] ~= nil then
      by_inst[inst] = false     -- set up once, closed since: an open with no setup before it shows it again (P.open)
    end
    local loads = P.loads[layer]
    if loads ~= nil then
      if loads[inst] ~= nil and loads[inst].fns[SHOW_WAIT] ~= nil then
        mark_unshown(layer, inst)
      end
      loads[inst] = nil
    end
  end

  --- Internal: the open of an instance. An instance closed since its last setup that opens with no new setup is the
  --- same instance shown again with what it held: a menu hidden and stopped under a child menu
  --- (VRFW.commands.MENU_HIDE_SUSPEND) loses its instances' readiness there, and they show again at its
  --- MENU_SHOW_RESUME with no setup (owner log 2026-11-25: after a pick the skill board's move row kept its old move,
  --- with the board's data and move window already new, until the screen was left). It is ready again and its
  --- every-setup paints run (they decide by layer: a badge slot hidden again); its own paints run only when one was
  --- added or asked again while it was closed (a row refilled under the child menu), since what they drew before the
  --- close is still on it. A VRFW.paint.hidden instance shown or hidden while it was closed takes that state now: the
  --- engine keeps the visibility it had at the close, so a page hidden under a child menu came back drawn over the next
  --- page and no later hide reached it, the state being already «hidden» (owner 2026-12-15, the player page's Spirit
  --- page over the formation's moves page after the skill board). Some layers close and open again every frame with no setup (retail title_menu_2 closes
  --- title02_04_version_ps in its own OnOpenLayer on PC; the team dock its team parameter guide; owner log 2026-12-05:
  --- 58,000 opens and two log commands each in 10 minutes): those run no command here. An instance that opens before
  --- its first setup is left to that setup; so is one the game made anew since (a layer group created again): it opens
  --- while it loads, where a question about its model closes the game, so the engine is asked whether it loads
  --- (IS_LOADING_LAYER: its own «waits for its setup» mark) before the first thing that counts on it (P.ready).
  function P.open(layer, inst)
    inst = inst or 0
    local by_inst = P.set_up[layer]
    if by_inst == nil or by_inst[inst] ~= false then
      return
    end
    by_inst[inst] = REOPENED
    local unshown, stale = P.unshown[layer], P.stale[layer]
    if #providers == 0 and not (unshown and unshown[inst]) and not (stale and stale[inst]) then
      return
    end
    if not P.ready(layer, inst) then
      return
    end
    if take_unshown(layer, inst) then
      apply_shown(layer, inst, P.shown(layer, inst))
    end
    for _, provider in ipairs(providers) do
      run_one(provider.id, provider.setup, layer, inst)
    end
    if not take_stale(layer, inst) then
      return
    end
    note_in_session("shown again", "instance shown again without a setup with paints changed meanwhile: they run (first one; the rest at debug level)",
      tostring(layer), tostring(inst))
    P.run(layer, inst)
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

  --- VRFW.paint.held(texture): true when the game holds texture `texture` (a path or its crc), loaded or still loading, in any menu (the command reads the global texture manager, nie.exe 0xC36E20). Safe at load.
  function P.held(texture)
    return VRFW.host.command(VRFW.commands.TEXTURE_LOADING, texture_crc(texture)) ~= nil
  end

  local function settle_frames()
    return VRFW.host.config("VRFW", "paint.texture_settle_frames", "number")
  end

  --- VRFW.paint.texture(path, id, fn[, request[, pending]]): loads texture file `path` once and runs fn(path) when it is in: now when it already is, else once from the framework's texture wait (no Lua runs meanwhile); a new fn under the same id replaces the old one. request(path), when given, sends the load instead of VRFW.host.menu_command (the image spill, which wraps that command, sends its own loads to the game's command under its wrapper). pending, when given, is the command the wait asks with the texture's crc (true = not in yet) instead of the game's loading command (the image spill waits on CMND_VRFW_TEXTURE_PENDING, «ready to draw»). Answers true when it ran now. Call only from OnInit, Step or another callback.
  function P.texture(path, id, fn, request, pending)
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
      if VRFW.host.command(VRFW.commands.VRFW_PAINT_TEXTURE_WAIT, crc, pending or VRFW.commands.TEXTURE_LOADING, settle_frames()) ~= true then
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

  --- VRFW.paint.loaded(layer, inst, id, fn[, loading]): fn(layer, inst) runs once the textures asked on set-up instance `inst` of `layer` so far (an emblem, a face, a sprite of an atlas not in yet) are in, from the framework's instance wait (no Lua runs meanwhile); for a part held hidden until its picture is applied. `loading`, when given, is the menu command the wait asks with (layer, inst) instead of the instance's texture loading byte (true = not in yet): VRFW.commands.IS_LOADING_LAYER waits for the whole instance, as retail does before an item icon. A new fn under the same id replaces the old one; asking again restarts the wait (the last `loading` asked counts); the instance's close drops it. Answers false when the instance is not set up. Call only from OnInit, Step or another callback.
  function P.loaded(layer, inst, id, fn, loading)
    inst = inst or 0
    if not P.ready(layer, inst) then
      return false
    end
    keep(slot_of(P.loads, layer, inst, true), id, fn)
    if VRFW.host.command(VRFW.commands.VRFW_PAINT_INSTANCE_WAIT, layer, inst,
        loading or VRFW.commands.LAYER_TEXTURE_LOADING, settle_frames()) ~= true then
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
      for _, first in ipairs(firsts) do
        run_one(first.id, first.fn, layer, inst or 0)
      end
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
