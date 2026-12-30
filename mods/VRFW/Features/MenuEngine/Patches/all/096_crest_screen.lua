-- lua_patch.scope: lazy
-- VRFW crest screen: what a screen that picks a team in a carousel of crests draws beside the game's own formation
-- panel (docs/framework/crest-screen.md): flat plates, text lines, crests with their own shape, the carousel, its
-- pointer zones, the panel moved to its place and a button guide of its own. BasicQOL's «Compete against my team» and
-- «Free match» are built on it. Nothing here runs per frame but `step`, which moves the crests while they slide.
-- Defines functions only: no engine call at load time.
if VRFW.crest_screen == nil then
  local S = {}
  --- Internal: metatable index of a crest screen.
  S.__index = S
  --- Advanced: Library: the drawing of a screen that picks a team in a carousel of crests (docs/framework/crest-screen.md).
  VRFW.crest_screen = S

  local crc = VRFW.crc32
  local OFF_SCREEN = 4000
  local PANEL = crc("mainmenu90_34_cpu_team_formation")
  -- the panel's own title: a crest screen draws its own
  local TITLE_MESHES = { crc("_cpu_title_base01"), crc("_cpu_icon_emblem_dmy01"), crc("_chronicle_gtxt_lv01"),
    crc("_chronicle_lv_num_dmy01"), crc("_chronicle_lv_num_dmy02"), crc("_cpu_icon_class_dmy01") }
  local TITLE_NAME, TITLE_LEVEL = crc("_text_team_name01"), crc("num_chronicle_lv")
  -- the button guide a screen has for where no top menu is open under it: its layers and their instances
  local GUIDES = { [crc("mainmenu01_06_base_button_guide")] = 1, [crc("mainmenu01_07_button_guide")] = 8,
    [crc("mainmenu01_10_return_arrow_button_guide")] = 1 }
  local TOP_MENU, HEADER = crc("soccer_top_menu"), crc("mainmenu90_01_header")
  -- the settings every crest screen has (px of the 1920 x 1080 design, y down); a screen names its own ones in `numbers`
  local NUMBERS = { "slide_frames", "crest_x", "crest_y", "crest_step", "crest_size", "arrow_x", "arrow_y", "arrow_w",
    "arrow_h", "panel_scale", "pitch_x", "pitch_y", "field_x", "field_y", "text_node_x", "priority_text" }
  local COLOURS = { "gold_colour", "text_colour" }

  local function menu(...)
    return VRFW.host.menu_command(...)
  end

  --- Advanced: A crest screen for `spec`: { menu = its script's name, owner = a name for its paints, mod, config = the
  --- prefix of its settings, numbers, colours = the settings of its own, plate, crest, text, icon = its layers (crc32; icon only with item icons), plate_count,
  --- reach = the crests at each side of the centre, looks = fn(L) -> places (optional: { [0] = { scale, alpha, tint } .. },
  --- else every crest the same with `crest_dim` beside the centre), log }.
  function S.new(spec)
    local s = setmetatable({}, S)
    s.spec, s.log = spec, spec.log
    s.menu_id = crc(spec.menu)
    s.emblem_keys, s.crests, s.plates = {}, {}, 0
    return s
  end

  --- Advanced: Reads the settings again (`s.L`) and starts with nothing drawn: the screen's OnInit.
  function S:open()
    local spec, L = self.spec, {}
    local config = VRFW.host.config
    for _, keys in ipairs({ NUMBERS, spec.numbers or {} }) do
      for _, key in ipairs(keys) do
        L[key] = config(spec.mod, spec.config .. key, "number")
      end
    end
    for _, keys in ipairs({ COLOURS, spec.colours or {} }) do
      for _, key in ipairs(keys) do
        local r, g, b = config(spec.mod, spec.config .. key, "number")
        L[key] = { r / 255, g / 255, b / 255 }
      end
    end
    -- the menus' contrast colour is the screen's gold when the player or the theme chose one
    local r, g, b = VRFW.ui_palette.contrast()
    if r ~= nil then
      L.gold_colour = { r, g, b }
    end
    self.L = L
    self.kit = VRFW.screen_kit.new({ log = self.log })
    self.pointer = VRFW.pointer.new()
    self.crests, self.plates, self.carousel = {}, 0, nil
    self.locked = false
    self.under = menu(VRFW.commands.IS_EXIST_MENU_OBJECT, TOP_MENU) == true
    --- Internal: the menu whose button guide shows: the top menu, or this one where no top menu is open under it.
    self.guide_menu = self.under and TOP_MENU or self.menu_id
    self:show_guide(true)
    self:watch_lock()
  end

  --- Internal: Follows whether the menu takes input (`s.locked`): the pointer moves nothing under a question or a window.
  function S:watch_lock()
    if self.watched then
      return
    end
    self.watched = true
    VRFW.host.hook_command(VRFW.commands.SET_INPUT_ENABLE_MENU_OBJECT, function(nxt, id, which, on, ...)
      if which == self.menu_id then
        self.locked = on == false
      end
      return nxt(id, which, on, ...)
    end, self.spec.owner .. ".lock", { menu = true })
  end

  -- ---------------------------------------------------------------- the button guide and the bars

  --- Advanced: Shows or hides the screen's own button guide; hidden always where a top menu shows its own.
  function S:show_guide(on)
    for layer, count in pairs(GUIDES) do
      for inst = 0, count - 1 do
        VRFW.paint.show(layer, inst, on and not self.under)
      end
    end
  end

  --- Advanced: Hides the header of the top menu under the screen, until `show_bars`.
  function S:hide_bars()
    self.bars = VRFW.menu_bars.hide(self.spec.owner, { TOP_MENU }, { HEADER })
  end

  --- Advanced: The top menu's header back: the screen's OnBack.
  function S:show_bars()
    if self.bars ~= nil then
      VRFW.menu_bars.show(self.spec.owner, self.bars)
      self.bars = nil
    end
  end

  -- ---------------------------------------------------------------- plates and texts

  --- Advanced: Starts the plates again from the first one, or from number `from` (the ones before it stay as drawn).
  function S:begin(from)
    self.plates = from or 0
  end

  --- Advanced: Hides the plates left from the last draw (one that needed more), once every plate is drawn.
  function S:finish()
    for i = self.plates, (self.drawn or self.plates) - 1 do
      self.kit.hide_off_screen(self.spec.plate, i)
    end
    self.drawn = self.plates
  end

  --- Advanced: The next free plate: shape `shape` of the plain atlas in colour `rgb`, its top left corner at (x, y).
  function S:plate(shape, rgb, alpha, x, y, w, h, priority)
    local i, layer = self.plates, self.spec.plate
    if i >= self.spec.plate_count then
      self.log("no plate left for", shape)
      return
    end
    self.plates = i + 1
    local C = VRFW.screen_kit.C
    self.kit.show(layer, i)
    self.kit.tinted_quad(layer, i, shape, rgb, x + w / 2, y + h / 2, w, h)
    self.kit.set(layer, i, "a", C.ALPHA, layer, i, 0, alpha)
    self.kit.set(layer, i, "prio", C.SET_PRIO, layer, i, priority, true)
  end

  local SIDES = { round_tl = { "top", "left" }, round_tr = { "top", "right" }, round_bl = { "bottom", "left" },
    round_br = { "bottom", "right" } }

  --- Advanced: A box with corners of radius `corner`, rounded at the sides `round` names ("top", "bottom", "left",
  --- "right"; nil = all).
  function S:box(x, y, w, h, corner, rgb, alpha, priority, round)
    VRFW.screen_art.round_box(x, y, w, h, corner, function(piece)
      local shape, at = piece.shape, SIDES[piece.shape]
      if not piece.corner or (round ~= nil and at[1] ~= round and at[2] ~= round) then
        shape = "square"
      end
      self:plate(shape, rgb, alpha, piece.cx - piece.w / 2, piece.cy - piece.h / 2, piece.w, piece.h, priority)
    end)
  end

  --- Advanced: The two arrows of the carousel, in the gold colour.
  function S:arrows(priority)
    local L = self.L
    for _, side in ipairs({ { "arrow_l", -1 }, { "arrow_r", 1 } }) do
      self:plate(side[1], L.gold_colour, 1, L.crest_x + side[2] * L.arrow_x - L.arrow_w / 2, L.arrow_y - L.arrow_h / 2,
        L.arrow_w, L.arrow_h, priority)
    end
  end

  local function byte(v) return math.floor(v * 255 + 0.5) end

  --- Advanced: Text line `line` with its middle at y; `align` 0 = its left edge at x, 0.5 = its centre, 1 = its right
  --- edge; cut to `room` px when it is wider; drawn at `priority` (the screen's priority_text without one). Answers its
  --- width in px (0 for no text, which hides the line).
  function S:write(line, text, x, y, scale, align, rgb, room, priority)
    local layer, T = self.spec.text, VRFW.screen_kit.TEXT_LINE
    local on = crc(T.TEXT_ON)
    if text == "" then
      self.kit.hide_off_screen(layer, line)
      return 0
    end
    local width = VRFW.text_fold.measure(layer, line, on, text)
    if width ~= nil and room ~= nil and width * scale > room then
      text = VRFW.text_fold.cut(text, VRFW.text_fold.units(text) * room / (width * scale))
      width = VRFW.text_fold.measure(layer, line, on, text)
    end
    width = (width or 0) * scale
    self.kit.show(layer, line)
    self.kit.scale(layer, line, scale, scale)
    menu(VRFW.commands.SET_MENU_TEXT_STRING, layer, on, text, line)
    menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, layer, on, true, line)
    menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, layer, crc(T.TEXT_OFF), false, line)
    menu(VRFW.commands.TEXT_COLOUR, layer, line, on, true,
      VRFW.text_colour(byte(rgb[1]) * 65536 + byte(rgb[2]) * 256 + byte(rgb[3])))
    self.kit.set(layer, line, "prio", VRFW.screen_kit.C.SET_PRIO, layer, line, priority or self.L.priority_text, true)
    self.kit.place(layer, line, x - width * align - self.L.text_node_x * scale, y)
    return width
  end

  -- ---------------------------------------------------------------- crests

  -- The crest's key name of an emblem id; nil when it has none.
  function S:emblem_key(emblem)
    local key = self.emblem_keys[emblem]
    if key == nil then
      key = VRFW.host.command(VRFW.commands.VRFW_EMBLEM_KEY, emblem)
      key = type(key) == "string" and key ~= "" and key or false
      self.emblem_keys[emblem] = key
    end
    return key or nil
  end

  --- Advanced: Crest instance `inst` shows the crest of emblem `emblem` (0 or nil = nothing) as it is: its own silhouette
  --- on nothing. The picture is the crest's own large texture; nothing is drawn while it is on its way.
  function S:crest(inst, emblem)
    local layer = self.spec.crest
    local function sprite(tex, name)
      menu(VRFW.screen_kit.C.SPRITE, layer, tex, name, VRFW.screen_kit.QUAD_SLOT, 0, inst)
    end
    local key = (emblem or 0) ~= 0 and self:emblem_key(emblem) or nil
    self.crests[inst] = key or false
    if key == nil then
      sprite(VRFW.screen_art.plain("blank"))
      return
    end
    local path = VRFW.atlases.EMBLEM_FOLDER .. key .. ".g4tx"
    if not VRFW.paint.texture_in(path) then
      sprite(VRFW.screen_art.plain("blank"))
    end
    VRFW.paint.texture(path, self.spec.owner .. ".crest" .. inst, function()
      if self.crests[inst] == key then
        sprite(crc(path), crc(key))
      end
    end)
  end

  --- Advanced: Crest instance `inst` standing still at (x, y) in a box of `size` px, lit; hidden without an emblem.
  function S:still_crest(inst, emblem, x, y, size)
    local C, layer, side = VRFW.screen_kit.C, self.spec.crest, size / VRFW.screen_kit.QUAD_SIDE
    menu(C.SCALE, layer, side, side, 1, inst)
    menu(C.POS, layer, x, -y, 0, inst)
    self:crest(inst, emblem)
    VRFW.screen_kit.tint(layer, inst, 1, 1, 1)
    menu(VRFW.commands.SET_LAYER_VISIBLE, layer, inst, self.crests[inst] ~= false)
  end

  -- The places of the carousel: `spec.looks` (scale of the crest's box, alpha, tint for each distance), else every crest
  -- the same, dimmed beside the centre. The one that comes in or goes out fades half a step past the last.
  function S:places()
    local L, reach, places = self.L, self.spec.reach, {}
    local lit = L.crest_size / VRFW.screen_kit.QUAD_SIDE
    local looks = self.spec.looks ~= nil and self.spec.looks(L) or nil
    for d = 0, reach do
      local look = looks ~= nil and looks[d] or { scale = 1, alpha = 1, tint = d == 0 and 1 or L.crest_dim }
      places[d] = { x = d * L.crest_step, y = 0, scale = lit * look.scale, alpha = look.alpha, tint = look.tint or 1 }
    end
    local last = places[reach]
    places[reach + 1] = { x = (reach + 0.5) * L.crest_step, y = 0, scale = last.scale, alpha = 0, tint = last.tint }
    return places
  end

  --- Advanced: Opens the carousel over `count` teams with item `index` (0-based) at its centre; `emblem_of(item)` = the
  --- emblem of an item, asked when its crest comes in. `instances` crests in all, the ones after the ring are the
  --- screen's own (`still_crest`).
  function S:open_carousel(count, index, emblem_of, priority, instances)
    local L, C, layer = self.L, VRFW.screen_kit.C, self.spec.crest
    for i = 0, instances - 1 do
      menu(C.SET_PRIO, layer, i, priority, true)
      menu(C.POS, layer, L.crest_x, -L.crest_y, 0, i)   -- the carousel measures its places from the centre one
    end
    self.emblem_of = emblem_of
    self.carousel = VRFW.layer_carousel.new({ parts = { { layer = layer } }, places = self:places(), frames = L.slide_frames,
      wrap = true, tint = function(inst, tint)
        VRFW.screen_kit.tint(layer, inst, tint, tint, tint)
      end })
    self:fill(self.carousel:open(count, index))
  end

  --- Internal: Draws the crests the carousel asks for ({ { instance, item } ... }).
  function S:fill(list)
    for _, at in ipairs(list or {}) do
      self:crest(at.instance, self.emblem_of(at.item))
    end
  end

  --- Advanced: One team on (1) or back (-1), sliding. Answers the item at the centre; nil at an end.
  function S:slide(direction)
    local ok, fill = self.carousel:move(direction)
    if not ok then
      return nil
    end
    self:fill({ fill })
    return self.carousel:centre_item()
  end

  --- Advanced: Item `index` at the centre at once.
  function S:jump(index)
    self:fill(self.carousel:jump(index))
  end

  --- Advanced: Moves the crests while they slide: the screen's Step.
  function S:step()
    self.carousel:step()
  end

  -- ---------------------------------------------------------------- the pointer

  --- Advanced: Lays the pointer's zones: a crest's is its steps from the centre one, the arrows' "left" and "right".
  function S:lay_zones()
    local L, P = self.L, self.pointer
    P.begin()
    for d = -self.spec.reach, self.spec.reach do
      P.box(L.crest_x + d * L.crest_step, L.crest_y, L.crest_step / 2, L.crest_size / 2, d)
    end
    P.box(L.crest_x - L.arrow_x, L.arrow_y, L.arrow_w, L.arrow_h, "left")
    P.box(L.crest_x + L.arrow_x, L.arrow_y, L.arrow_w, L.arrow_h, "right")
  end

  --- Advanced: Reads the pointer (asked of the game only on input news): `move(-1 | 1)` for the wheel, an arrow or the
  --- crest beside the centre, `go(item)` for a crest farther away. Nothing while the menu takes no input.
  function S:poll_pointer(move, go)
    local ev = self.pointer.poll()
    if self.locked then
      return
    end
    if ev.wheel ~= nil then
      move(ev.wheel)
    elseif ev.click == "left" or ev.click == -1 then
      move(-1)
    elseif ev.click == "right" or ev.click == 1 then
      move(1)
    elseif type(ev.click) == "number" and ev.click ~= 0 then
      local item = self.carousel:item_near(self.carousel:centre_item(), ev.click)
      if item ~= nil then
        go(item)
      end
    end
  end

  --- Advanced: True while an Accept comes from a click on the crests: that click picked a team, it is no Accept.
  function S:clicked()
    return self.pointer.taken and self.pointer.hot ~= nil
  end

  -- ---------------------------------------------------------------- the game's layers

  --- Advanced: The game's formation panel at its place and scale, without its title: the pitch's centre at (pitch_x,
  --- pitch_y). The pitch, the cards, the coach and what mods hang on them follow it (attached layers take the whole
  --- transform).
  function S:place_panel()
    local L = self.L
    menu(VRFW.commands.SET_LAYER_LOCAL_SCALE, PANEL, L.panel_scale, L.panel_scale, 1, 0)
    menu(VRFW.commands.SET_LAYER_LOCAL_POS, PANEL, L.pitch_x - L.field_x * L.panel_scale,
      L.field_y * L.panel_scale - L.pitch_y, 0, 0)
    self:hide_title()
  end

  --- Advanced: Hides the panel's own title again, after a script wrote it.
  function S:hide_title()
    for _, mesh in ipairs(TITLE_MESHES) do
      menu(VRFW.commands.SET_MESH_VISIBLE, PANEL, mesh, false, 0)
    end
    menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, PANEL, TITLE_NAME, false, 0)
    menu(VRFW.commands.PRIM_VISIBLE, PANEL, 0, TITLE_LEVEL, false)
  end

  --- Advanced: Runs the script's own draw of the panel, `fn(...)`, without its title. Answers the level it gave the panel
  --- (nil = none), then fn's results.
  function S:draw_panel(fn, ...)
    local level
    local function no_title(command, id, layer, ...)
      if layer ~= PANEL then
        return command(id, layer, ...)
      end
    end
    return (function(...)
      return level, ...
    end)(VRFW.host.with_commands({ menu = {
      [VRFW.commands.SET_MENU_TEXT_STRING] = no_title,
      [VRFW.commands.SET_ICON_TEXTURE] = no_title,
      [VRFW.commands.PRIM_VALUE] = function(command, id, layer, inst, prim, value, ...)
        if layer ~= PANEL then
          return command(id, layer, inst, prim, value, ...)
        end
        level = value
      end,
      [VRFW.commands.PRIM_VISIBLE] = no_title,
    } }, fn, ...))
  end

  --- Advanced: Takes layer `layer` off the screen. A list places its rows at the places of its layout and ignores its
  --- layer's position, so its root node `root` moves: the rows, their cursor and their marks go with it
  --- (docs/framework/header-shift.md).
  function S.park(layer, root)
    if root ~= nil then
      menu(VRFW.commands.NODE_POSITION, layer, 0, root, 0, -OFF_SCREEN)
    else
      menu(VRFW.commands.SET_LAYER_LOCAL_POS, layer, -OFF_SCREEN, OFF_SCREEN, 0, 0)
    end
  end

  --- Advanced: The screen's OnSetupLayer: an instance of its own layers is off the screen until it is drawn, and a text
  --- line (a list row) loses its row look. Answers true for a layer of the screen's.
  function S:setup_layer(layer, inst)
    local spec = self.spec
    if layer ~= spec.plate and layer ~= spec.crest and layer ~= spec.text and layer ~= spec.icon then
      return false
    end
    self.kit.forget(layer, inst)
    self.kit.hide_off_screen(layer, inst)
    if layer == spec.text then
      for _, mesh in ipairs(VRFW.screen_kit.TEXT_LINE.ROW_MESHES) do
        menu(VRFW.commands.SET_MESH_VISIBLE, layer, crc(mesh), false, inst)
      end
      menu(VRFW.commands.SET_LAYER_ATTACH_LOCATOR_TRACE, layer, inst, VRFW.screen_kit.CURSOR_LOCATOR, false)
    end
    return true
  end

  --- Advanced: Forgets what was drawn: an open puts every instance back where its layout has it.
  function S:forget()
    self.kit.forget()
  end

  --- Internal: Hides the own guide's layers from the menu's start (`show_guide` shows them).
  function S.hide_guide()
    for layer in pairs(GUIDES) do
      VRFW.paint.hidden({ layer })
    end
  end
end
