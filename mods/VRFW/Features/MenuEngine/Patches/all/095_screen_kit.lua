-- lua_patch.scope: lazy
if VRFW.screen_kit == nil then
  local C = {
    OPEN_LAYER = 629267548,      -- CMND_OPEN_LAYER (layer, instance)
    VISIBLE = VRFW.commands.SET_LAYER_VISIBLE,         -- CMND_SET_LAYER_VISIBLE (layer, instance, on)
    POS = VRFW.commands.SET_LAYER_LOCAL_POS,            -- CMND_SET_LAYER_LOCAL_POS (layer, x, y, z, instance)
    SCALE = 3778714801,          -- CMND_SET_LAYER_LOCAL_SCALE (layer, sx, sy, sz, instance)
    SPRITE = 558735651,          -- (layer, texture crc, sprite crc, sprite slot, 0, instance)
    ALPHA = VRFW.commands.SET_LAYER_MODEL_ALPHA,          -- (layer, instance, 0, alpha)
    GET_PRIO = 1018283794,       -- CMND_GET_DRAW_PRIORITY (layer, instance)
    SET_PRIO = 1491630496,       -- CMND_SET_DRAW_PRIORITY (layer, instance, priority, children)
  }
  local QUAD_SLOT, QUAD_SIDE = 1909474081 --[[icon_new01]], 36
  local QUAD_MESH = VRFW.crc32("_icon_new01")   -- the mesh of that slot (SET_ITEM_ICON names both)

  -- the cmn01_10 quad's colour preset (Menus/quad_tint.toml: every clone of the quad object has it); the game never tints
  -- that quad by CMND_SET_PRIM_COLOR
  local QUAD_TINT = VRFW.name_ids.vrfw_quad_tint
  local CURSOR_LOCATOR = VRFW.name_ids.cursor
  local FOCUS_SET, LIST_NUM = VRFW.commands.FOCUS_MOVE, VRFW.commands.FOCUS_COUNT  -- (layer, row) the list focus / (layer, n) the list size
  local OFF_SCREEN = 4000
  local WHITE = {1, 1, 1}
  -- a press acts KEY_DELAY frames after it (a handler that reported the key first wins); a held repeating key repeats
  -- in real time (VRFW.key_repeat) at the pace 20 frames, then 6 frames, gave at 60 fps
  local KEY_DELAY = 2
  local REPEAT_FIRST_FRAMES, REPEAT_EVERY_FRAMES = 20, 6

  local function Menu(cmd, ...)
    return VRFW.host.menu_command(cmd, ...)
  end

  local function Crc(text)
    if VRFW.ids ~= nil then
      return VRFW.ids.crc32(text)
    end
    return VRFW.crc32(text)
  end

  local function Key(layer, idx)
    return layer .. ":" .. idx
  end

  local kits = 0   -- the kits made in this script: each one waits for its textures under its own paint id
  local crest_keys = {}   -- emblem id -> its key name ("" unknown), asked once (CMND_VRFW_EMBLEM_KEY)
  local icon_atlases = {} -- item id -> { the atlases its icon is drawn from }, asked once (CMND_VRFW_ITEM_ICON_ATLASES)

  -- Runs fn() once every atlas of list `paths` from place `at` on is in (VRFW.paint.texture, wait `id`); now when all are.
  local function with_atlases(paths, at, id, fn)
    local path = paths[at]
    if path == nil then return fn() end
    VRFW.paint.texture(path, id, function() with_atlases(paths, at + 1, id, fn) end)
  end

  -- The atlases the icon of item `item` is drawn from: the game's sheet of its key, then the mod atlas that serves it.
  local function atlases_of(item)
    local paths = icon_atlases[item]
    if paths == nil then
      paths = {}
      local sheet, own = VRFW.host.command(VRFW.commands.VRFW_ITEM_ICON_ATLASES, item)
      if type(sheet) == "string" then paths[1] = sheet end
      if type(own) == "string" then paths[#paths + 1] = own end
      icon_atlases[item] = paths
    end
    return paths
  end

  local function New(opts)
    opts = opts or {}
    local K = {caps = opts.caps or {}, waiting = false}
    local quad_slot, quad_side = opts.quad_slot or QUAD_SLOT, opts.quad_side or QUAD_SIDE
    local quad_mesh = opts.quad_mesh or QUAD_MESH
    kits = kits + 1
    local paint_id = "VRFW.screen_kit." .. kits
    local sent, opened, shown, used, loaded, prio, full = {}, {}, {}, {}, {}, {}, {}
    local tinted = {}
    -- the item icon quads: Key(layer, idx) -> {layer, idx, item} of the icon asked on it (K.item_icon)
    local icons = {}
    -- the layers whose item icon the game refused (logged once each: K.item_icon)
    local icon_refused = {}
    local icon_paint, icon_load = paint_id .. ".item_icon", paint_id .. ".item_icon_request"
    local keys = {held = {}, press = {}, reported = {}, acted = {}, beats = {}, frame = 0}
    local pointer = nil

    local function Log(...)
      if opts.log ~= nil then
        pcall(opts.log, ...)
      end
    end

    -- Quad (layer, idx) no longer shows an item icon: its paint and its wait are dropped.
    local function DropIcon(layer, idx)
      local k = Key(layer, idx)
      if icons[k] ~= nil then
        icons[k] = nil
        VRFW.paint.off(layer, idx, icon_paint)
        VRFW.paint.unload(layer, idx, icon_load)
      end
    end

    --- Forgets everything drawn and the key state.
    function K.reset()
      for _, at in pairs(icons) do
        DropIcon(at[1], at[2])
      end
      sent, opened, shown, used, loaded, prio, full = {}, {}, {}, {}, {}, {}, {}
      tinted = {}
      keys = {held = {}, press = {}, reported = {}, acted = {}, beats = {}, frame = 0}
      K.waiting = false
    end

    --- Starts a new draw: no slot used yet.
    function K.begin()
      used = {}
      K.waiting = false
    end

    --- Sends property `prop` of (layer, idx) only when its arguments changed.
    function K.set(layer, idx, prop, cmd, ...)
      local k = Key(layer, idx) .. ":" .. prop
      local a = table.pack(...)
      local sig = {}
      for i = 1, a.n do
        sig[#sig + 1] = tostring(a[i])
      end
      sig = table.concat(sig, ",")
      if sent[k] == sig then
        return
      end
      sent[k] = sig
      Menu(cmd, ...)
    end

    --- Forgets the sent values of (layer, idx, prop), or all of them with no layer.
    function K.forget(layer, idx, prop)
      if layer == nil then
        sent = {}
        return
      end
      if prop ~= nil then
        sent[Key(layer, idx) .. ":" .. prop] = nil
        return
      end
      local prefix = Key(layer, idx) .. ":"
      for k in pairs(sent) do
        if string.sub(k, 1, #prefix) == prefix then
          sent[k] = nil
        end
      end
    end

    --- The next free instance of `layer`; nil when it is full.
    function K.slot(layer)
      local n = used[layer] or 0
      if n >= (K.caps[layer] or 0) then
        if not full[layer] then
          full[layer] = true
          Log("pool full: layer", layer, "has", K.caps[layer] or 0, "instances")
        end
        return nil
      end
      used[layer] = n + 1
      if not opened[Key(layer, n)] then
        Menu(C.OPEN_LAYER, layer, n)
        opened[Key(layer, n)] = true
      end
      return n
    end

    --- Shows (layer, idx).
    function K.show(layer, idx)
      K.set(layer, idx, "vis", C.VISIBLE, layer, idx, true)
      shown[Key(layer, idx)] = {layer, idx}
    end

    local function Hide(k, at)
      K.set(at[1], at[2], "vis", C.VISIBLE, at[1], at[2], false)
      shown[k] = nil
    end

    --- Hides (layer, idx).
    function K.hide(layer, idx)
      Hide(Key(layer, idx), {layer, idx})
    end

    --- Hides (layer, idx) and moves it off the screen.
    function K.hide_off_screen(layer, idx)
      K.hide(layer, idx)
      K.set(layer, idx, "pos", C.POS, layer, -OFF_SCREEN, OFF_SCREEN, 0, idx)
    end

    --- Hides the instances this draw did not use; `on_hide` gets each one.
    function K.finish(on_hide)
      for k, at in pairs(shown) do
        if at[2] >= (used[at[1]] or 0) then
          Hide(k, at)
          if on_hide ~= nil then
            pcall(on_hide, at[1], at[2])
          end
        end
      end
    end

    --- Hides every shown instance, of `layer` when given.
    function K.hide_all(layer)
      for k, at in pairs(shown) do
        if layer == nil or at[1] == layer then
          Hide(k, at)
        end
      end
    end

    --- True while a texture this kit asked for is not in yet.
    function K.pending()
      for _, state in pairs(loaded) do
        if state == "loading" then
          return true
        end
      end
      return false
    end

    -- A texture this kit waits for came in: the screen hears of it (opts.on_texture), and once a draw that skipped a
    -- picture has every texture it asked for, the screen draws again (opts.redraw).
    local function texture_in(path)
      if loaded[path] ~= "loading" then
        return
      end
      loaded[path] = true
      if opts.on_texture ~= nil then
        pcall(opts.on_texture, path, true)
      end
      if K.waiting and opts.redraw ~= nil and not K.pending() then
        pcall(opts.redraw)
      end
    end

    --- True once texture `path` is in; the first call asks for it (VRFW.paint.texture), later calls only read.
    function K.tex_ready(path)
      if type(path) ~= "string" then
        Log("not a texture path", tostring(path))
        return false
      end
      local state = loaded[path]
      if state == true or state == "loading" then
        return state == true
      end
      if VRFW.paint.texture_in(path) then
        loaded[path] = true
        return true
      end
      loaded[path] = "loading"
      VRFW.paint.texture(path, paint_id, texture_in)
      return false
    end

    --- The base draw priority of `layer`, or false.
    function K.base_prio(layer)
      if prio[layer] == nil then
        local p = Menu(C.GET_PRIO, layer, 0)
        prio[layer] = type(p) == "number" and p or false
      end
      return prio[layer]
    end

    --- Draws a quad of `tex` and `sprite`; answers its instance, or nil.
    function K.quad(layer, tex, sprite, x, y, w, h, o)
      o = o or {}
      local ready
      if opts.tex_ready ~= nil then
        ready = opts.tex_ready(tex)
      else
        ready = K.tex_ready(tex)
      end
      if not ready then
        if type(tex) == "string" then
          K.waiting = true
        end
        return nil
      end
      local i = K.slot(layer)
      if i == nil then
        return nil
      end
      DropIcon(layer, i)
      K.show(layer, i)
      local sprite_id = type(sprite) == "number" and sprite or Crc(sprite)
      K.set(layer, i, "sc", C.SCALE, layer, (o.flip and -w or w) / quad_side, h / quad_side, 1, i)
      K.set(layer, i, "sp", C.SPRITE, layer, Crc(tex), sprite_id, quad_slot, 0, i)
      K.set(layer, i, "pos", C.POS, layer, x + w / 2, -(y + h / 2), 0, i)
      K.set(layer, i, "a", C.ALPHA, layer, i, 0, o.alpha or 1)
      local base = K.base_prio(layer)
      if base then
        K.set(layer, i, "prio", C.SET_PRIO, layer, i, base + (o.raise or 0), true)
      end
      return i
    end

    --- Draws crest `emblem` (an emblem id, or its key name) w x h with its left top at (x, y), from the crest's own large
    --- texture (VRFW.atlases.EMBLEM_FOLDER <key>.g4tx, sprite <key>: never a small icon scaled up) on a cmn01_10 quad
    --- layer; answers its instance, or nil (no crest, an unknown id, a texture still loading).
    function K.crest(layer, emblem, x, y, w, h, o)
      local key = emblem
      if type(emblem) == "number" then
        key = crest_keys[emblem]
        if key == nil then
          local got = VRFW.host.command(VRFW.commands.VRFW_EMBLEM_KEY, emblem)
          key = type(got) == "string" and got or ""
          crest_keys[emblem] = key
        end
      end
      if type(key) ~= "string" or key == "" then
        return nil
      end
      return K.quad(layer, VRFW.atlases.EMBLEM_FOLDER .. key .. ".g4tx", key, x, y, w, h, o)
    end

    --- Scales (layer, idx).
    function K.scale(layer, idx, sx, sy)
      K.set(layer, idx, "sc", C.SCALE, layer, sx, sy, 1, idx)
    end

    --- Places (layer, idx) in screen pixels, y down.
    function K.place(layer, idx, x, y)
      K.set(layer, idx, "pos", C.POS, layer, x, -y, 0, idx)
    end

    --- Colours (layer, idx) with `rgb` (its white sprite times `rgb`), sent only when it changed.
    function K.colour(layer, idx, rgb)
      K.set(layer, idx, "col", VRFW.commands.MATERIAL_COLOR, layer, idx, QUAD_TINT, rgb[1], rgb[2], rgb[3])
    end

    --- Shows a quad of texture `tex_crc`, its sprite times the colour `rgb` when given (a white sprite takes the colour);
    --- answers false when the sprite was refused.
    function K.textured_quad(layer, idx, tex_crc, sprite_crc, x, y, w, h, rgb)
      DropIcon(layer, idx)
      K.set(layer, idx, "vis", C.VISIBLE, layer, idx, true)
      K.scale(layer, idx, w / quad_side, h / quad_side)
      local ok = Menu(C.SPRITE, layer, tex_crc, sprite_crc, quad_slot, 0, idx)
      K.forget(layer, idx, "sp")
      K.place(layer, idx, x, y)
      local k = Key(layer, idx)
      if rgb ~= nil or tinted[k] then
        tinted[k] = rgb
        K.colour(layer, idx, rgb or WHITE)
      end
      return ok
    end

    --- Shows the own icon of item `item` (an item id, of the game or of any mod) on quad (layer, idx), centred on (x, y),
    --- w x h. The atlases it is drawn from are found from the item and loaded here: no menu lists them. The icon is asked
    --- once per quad and item, as retail asks one: at the quad's setup (now when it is set up) the quad gets the plain
    --- blank sprite (the game puts an item icon only on a quad whose sprite is set), and once its atlases are in and that
    --- instance finished loading (VRFW.paint.loaded on CMND_IS_LOADING_LAYER, as retail waits) the game's item icon command; an icon
    --- asked on a still-loading instance never shows, and a sprite set again on the quad wipes the icon. A later setup asks it again; a later draw of the same item
    --- only places the quad. The quad must keep this item from draw to draw: a sprite drawn on it (K.textured_quad,
    --- K.quad, K.reset) drops the icon. The layer's object must carry the retail CMenuIconSwapComponent (VRFW's item
    --- icon quad object `vrfw_pick_overlay` does; the plain cmn01_10 quads such as `vrfw_pc_plate` do not): the game
    --- answers false and draws nothing on one without it, which is logged once per layer (docs/framework/paint.md).
    function K.item_icon(layer, idx, item, x, y, w, h)
      K.set(layer, idx, "vis", C.VISIBLE, layer, idx, true)
      K.scale(layer, idx, w / quad_side, h / quad_side)
      K.place(layer, idx, x, y)
      local k = Key(layer, idx)
      if tinted[k] then
        tinted[k] = nil
        K.colour(layer, idx, WHITE)
      end
      K.icon_on(layer, idx, item)
    end

    --- Asks the own icon of item `item` on quad (layer, idx) as K.item_icon does, and leaves the quad where it is and as
    --- big as it is: for a quad of a layer the menu places itself (a button), named by the kit's quad_mesh / quad_slot.
    function K.icon_on(layer, idx, item)
      local k = Key(layer, idx)
      local at = icons[k]
      if at ~= nil and at[3] == item then
        return
      end
      icons[k] = {layer, idx, item}
      K.forget(layer, idx, "sp")
      VRFW.paint.on(layer, idx, icon_paint, function(l, i)
        local tex_crc, sprite_crc = VRFW.screen_art.plain("blank")
        -- the game ignores an icon its picture slot already holds, and the blank sprite wiped it from the quad
        Menu(VRFW.commands.MODEL_SLOT_RESET, l, i, quad_slot)
        Menu(C.SPRITE, l, tex_crc, sprite_crc, quad_slot, 0, i)
        Menu(VRFW.commands.SET_MESH_VISIBLE, l, quad_mesh, true, i)   -- the slot's reset hides the mesh
        with_atlases(atlases_of(item), 1, icon_load .. " " .. k, function()
          if icons[k] == nil or icons[k][3] ~= item then return end   -- the quad shows something else by now
          VRFW.paint.loaded(l, i, icon_load, function(l2, i2)
            if Menu(VRFW.commands.SET_ITEM_ICON, l2, i2, quad_mesh, quad_slot, item) == false and not icon_refused[l2] then
              icon_refused[l2] = true
              Log("item icon refused on layer", VRFW.ids.hex_text(l2), "instance", i2, "item", VRFW.ids.hex_text(item),
                ": its object lacks CMenuIconSwapComponent (use vrfw_pick_overlay, docs/framework/paint.md)")
            end
          end, VRFW.commands.IS_LOADING_LAYER)
        end)
      end)
    end

    --- The hash of `path` once it is in; nil for no path, false while it is not in yet.
    function K.texture(path)
      if path == nil or path == "" then
        return nil
      end
      if path == VRFW.screen_art.PLAIN then
        return Crc(path)              -- a resource of every screen that uses it: never loaded here
      end
      if K.tex_ready(path) then
        return Crc(path)
      end
      K.waiting = true
      return false
    end

    --- Shows plain shape `shape` (VRFW.screen_art.plain) on quad (layer, idx), coloured `rgb` ({r, g, b}, 0..1).
    function K.tinted_quad(layer, idx, shape, rgb, x, y, w, h)
      local tex_crc, sprite_crc = VRFW.screen_art.plain(shape)
      K.textured_quad(layer, idx, tex_crc, sprite_crc, x, y, w, h, rgb)
    end

    --- Draws the art of `role`; answers true, or false when it has none.
    function K.art_quad(layer, idx, role, x, y, w, h)
      local a = opts.art ~= nil and opts.art[role] or nil
      if a ~= nil and a.res then
        if K.textured_quad(layer, idx, Crc(a.atlas), a.crc, x, y, w, h) ~= false then
          return true
        end
        a = nil
      end
      if a ~= nil then
        local tex_crc = K.texture(a.atlas)
        if tex_crc == false then
          K.hide_off_screen(layer, idx)
          return false
        end
        if tex_crc ~= nil and K.textured_quad(layer, idx, tex_crc, a.crc, x, y, w, h) ~= false then
          return true
        end
      end
      local f = opts.fallback ~= nil and opts.fallback[role] or opts.fallback_any or {"square", WHITE}
      K.tinted_quad(layer, idx, f[1], f[2], x, y, w, h)
      return true
    end

    --- Text `id` (a text id or a row name) through VRFW.host.text; "" when it is missing.
    function K.text(id)
      return VRFW.host.text(id)
    end

    --- Text `id` with its {1}, {2}... filled by the arguments (VRFW.text_fold.fill_template).
    function K.format(id, ...)
      return VRFW.text_fold.fill_template(K.text(id), ...)
    end

    --- True while `key` is held (VRFW.key_repeat.held: a level, also for a key the game repeats by itself).
    function K.key_pressed(key)
      return VRFW.key_repeat.held(key)
    end

    --- Marks `name` reported this frame.
    function K.key_reported(name)
      keys.reported[name] = keys.frame
    end

    -- The repeat beat of key `name` (VRFW.key_repeat), made on its first read.
    local function KeyBeat(name)
      local beat = keys.beats[name]
      if beat == nil then
        local R = VRFW.key_repeat
        beat = R.new(R.frames_ms(REPEAT_FIRST_FRAMES), R.frames_ms(REPEAT_EVERY_FRAMES))
        keys.beats[name] = beat
      end
      return beat
    end

    --- One frame of key navigation: calls `nav` and `act` (`o.repeat_keys`: the names that repeat while held).
    function K.poll_keys(nav, act, o)
      o = o or {}
      local delay = o.delay or KEY_DELAY
      local enabled = o.enabled ~= false
      local repeats = o.repeat_keys
      keys.frame = keys.frame + 1
      local now = keys.frame
      for name, key in pairs(nav) do
        local on = K.key_pressed(key)
        if on and not keys.held[name] then
          keys.press[name], keys.acted[name] = now, nil
        elseif not on then
          keys.press[name], keys.acted[name] = nil, nil
        end
        keys.held[name] = on
        local beat = KeyBeat(name):beat(on or nil, repeats ~= nil and repeats[name] == true)
        local p = keys.press[name]
        if p ~= nil and enabled then
          if now - p == delay and (keys.reported[name] or -100) < p - delay then
            keys.acted[name] = true
            act(name)
          elseif beat ~= nil and beat > 0 and keys.acted[name] and now - p > delay then
            act(name)
          end
        end
      end
    end

    --- The screen's pointer (created once).
    function K.pointer()
      if pointer == nil then
        pointer = VRFW.pointer.new()
      end
      return pointer
    end

    --- Polls the pointer over `zones`; answers its events.
    function K.poll_pointer(zones)
      local P = K.pointer()
      P.begin()
      for id, z in pairs(zones or {}) do
        P.box(z.x, z.y, z.hw, z.hh, id)
      end
      return P.poll()
    end

    --- Hides the list cursor layer and anchors the list.
    function K.open_list_anchor(layer, cursor_layer, locator)
      if cursor_layer ~= nil then
        Menu(C.VISIBLE, cursor_layer, 0, false)
      end
      Menu(VRFW.commands.SET_ENABLE_CTRL_FOCUS, layer, true)
      Menu(LIST_NUM, layer, 1)
      Menu(FOCUS_SET, layer, 0)
      Menu(VRFW.commands.SET_LAYER_ATTACH_LOCATOR_TRACE, layer, 0, locator or CURSOR_LOCATOR, false)
      Menu(C.POS, layer, -OFF_SCREEN, OFF_SCREEN, 0, 0)
    end

    return K
  end

  --- Advanced: Screen kit: the new constructor and the command constants C.
  -- QUAD_SIDE: the side in px of the cmn01_10 quad at scale 1, which every quad drawing scales from; QUAD_SLOT: that
  -- quad's sprite node (icon_new01); QUAD_TINT: its colour preset (CMND_MATERIAL_COLOR). tint(layer, idx, r, g, b):
  -- colours a quad of any clone of the cmn01_10 quad object at once (a screen without a kit). CURSOR_LOCATOR: the list item's
  -- cursor locator that open_list_anchor stops tracing. TEXT_LINE: the node names of the save list item a screen uses
  -- as a text line (save01_02_list_item): its light and dark text nodes and the meshes of its row look it hides.
  local function Tint(layer, idx, r, g, b)
    Menu(VRFW.commands.MATERIAL_COLOR, layer, idx, QUAD_TINT, r, g, b)
  end

  VRFW.screen_kit = {new = New, C = C, QUAD_SIDE = QUAD_SIDE, QUAD_SLOT = QUAD_SLOT, QUAD_TINT = QUAD_TINT, tint = Tint,
    CURSOR_LOCATOR = CURSOR_LOCATOR,
    TEXT_LINE = {TEXT_ON = "_text_list01_on", TEXT_OFF = "_text_list01_off",
      ROW_MESHES = {"_list_base_s01_on", "_list_base_s01_off", "_list_base_s01_ok", "_list_base_s01_ol",
        "_list_icon_dmy_s01_on", "_list_icon_dmy_s01_off", "_list_icon_dmy_s01_ok", "_dmy_list01_on", "_dmy_list01_off"}}}
end
