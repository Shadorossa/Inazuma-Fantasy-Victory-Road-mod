-- lua_patch.scope: menus (wraps OnOpenLayer, OnChangeFocus and OnEnter at load in every menu)

-- VRFW › disabled rows (every menu VM; script side Features/ModOptions/Scripts/disabled_rows.lua; docs/framework/disabled-rows.md).
-- A row a mod declares ([[VRFW.Menu.DisabledRow]]) stays on screen and focusable, is painted with the retail disabled
-- look when its layer opens, its help bar says why while it has the focus (reason + help_layer), and its confirm only
-- plays the game's refusal sound. The look and the sound are VRFW's
-- [config.disabled_rows]; VRFW.disabled_rows.paint / refuse give the same look and sound to a menu's own rows or cards.
if VRFW.disabled_rows == nil then
  local K = VRFW.commands
  local CONFIG = "disabled_rows."
  -- The answer of a script's OnEnter that refuses the confirm, as the retail menus refuse their own disabled rows.
  local REFUSED = 1
  local M = {
    rows = nil,     -- [layer crc] = { [instance] = declared row } of this VM's menu, read at its first callback
    look = nil,     -- the [config.disabled_rows] look, read at the first paint
    card = nil,     -- the [config.disabled_rows] card_tint {r, g, b}, read at the first card paint
    log = nil,
  }
  --- Advanced: Disabled rows: the retail disabled look and refusal sound for menu rows, buttons and cards; declared rows are applied by VRFW itself.
  VRFW.disabled_rows = M

  -- The menu script this VM runs, read while the patch file loads.
  local HERE = VRFW.host.script()

  local function log(...)
    if M.log == nil then M.log = VRFW.logger.new("VRFW.DisabledRows") end
    M.log(...)
  end

  -- The values of config `key`, each of type `kind` ("string" or "number").
  local function config(key, kind)
    return table.pack(VRFW.host.config_optional("VRFW", CONFIG .. key, kind))
  end

  -- A list of node names of the config as their crc32 ids; a missing list is empty.
  local function config_nodes(key)
    local r, nodes = config(key, "string"), {}
    for i = 1, r.n do
      if type(r[i]) == "string" then nodes[#nodes + 1] = VRFW.name_ids[r[i]] end
    end
    return nodes
  end

  -- The look of the config, read once per VM.
  local function look()
    if M.look == nil then
      local shade, material = config("shade", "number")[1], config("material", "string")[1]
      local focused, unfocused = config("text_colour_focused", "number")[1], config("text_colour_unfocused", "number")[1]
      local sound = config("sound", "string")[1]
      if type(shade) ~= "number" or type(material) ~= "string" or type(focused) ~= "number"
        or type(unfocused) ~= "number" or type(sound) ~= "string" then
        log("ERROR options.toml [config.disabled_rows] lacks shade, material, text colours or sound: rows are drawn as the game draws them")
        M.look = false
      else
        M.look = {
          shade = shade, material = VRFW.name_ids[material], sound = VRFW.name_ids[sound],
          focused = { colour = focused, nodes = config_nodes("text_nodes_focused") },
          unfocused = { colour = unfocused, nodes = config_nodes("text_nodes_unfocused") },
        }
      end
    end
    return M.look or nil
  end

  local function names(list)
    local ids = {}
    for _, name in ipairs(list) do ids[#ids + 1] = VRFW.name_ids[name] end
    return ids
  end

  --- Advanced: Paints row `instance` of layer `layer` (crc32 ids) with the disabled look (`on` true) or gives it back its own (`on` false). `own` (optional) names what the row has instead of the retail list row's: { material = name, text_nodes_focused = {names}, text_nodes_unfocused = {names} } (a card band: its material, {} = no text recoloured). Call only from OnInit, Step or another callback.
  function M.paint(layer, instance, on, own)
    local L = look()
    if L == nil then return end
    own = own or {}
    local material = type(own.material) == "string" and VRFW.name_ids[own.material] or L.material
    local f = on and L.shade or 1
    VRFW.host.menu_command(K.MATERIAL_COLOR, layer, instance, material, f, f, f)
    for _, part in ipairs({ { L.focused, own.text_nodes_focused }, { L.unfocused, own.text_nodes_unfocused } }) do
      local style, nodes = part[1], type(part[2]) == "table" and names(part[2]) or part[1].nodes
      for _, node in ipairs(nodes) do
        VRFW.host.menu_command(K.TEXT_COLOUR, layer, instance, node, on == true, on and VRFW.text_colour(style.colour) or 0)
      end
    end
  end

  -- The disabled card tint of the config, read once per VM.
  local function card_tint()
    if M.card == nil then
      local r = config("card_tint", "number")
      if r.n == 3 and type(r[1]) == "number" and type(r[2]) == "number" and type(r[3]) == "number" then
        M.card = { r[1], r[2], r[3] }
      else
        log("ERROR options.toml [config.disabled_rows] card_tint is not three numbers: disabled cards are drawn as the game draws them")
        M.card = false
      end
    end
    return M.card or nil
  end

  --- Advanced: Paints material `material` (crc32) of instance `instance` of layer `layer` (crc32) with the disabled card look: its colour `base` ({r, g, b} 0..1, optional, white) times [config.disabled_rows] card_tint, so a disabled or locked card's picture and icons are grey and dim on every screen while its texts stay as drawn. The game's material colour only multiplies (it cannot take saturation away), as the retail gray_out look does. Call only from OnInit, Step or another callback.
  function M.paint_card(layer, instance, material, base)
    local t = card_tint()
    if t == nil then return end
    local b = type(base) == "table" and base or { 1, 1, 1 }
    VRFW.host.menu_command(K.MATERIAL_COLOR, layer, instance, material, b[1] * t[1], b[2] * t[2], b[3] * t[3])
  end

  -- A number of the config, read once per VM (false = missing, logged once).
  local numbers = {}
  local function config_number(key)
    if numbers[key] == nil then
      local v = config(key, "number")[1]
      if type(v) ~= "number" then
        log("ERROR options.toml [config.disabled_rows] lacks the number " .. key)
        v = false
      end
      numbers[key] = v
    end
    return numbers[key] or nil
  end

  --- Advanced: Dims text node `node` (crc32) of instance `instance` of layer `layer` (crc32) with the disabled text look ([config.disabled_rows] text_shade, the retail GrayoutListItemLayer's text shade): a disabled text that is not a list row, such as a button guide; `on` false (optional, default true) gives the text its own look back. Call only from OnInit, Step or another callback.
  function M.dim_text(layer, instance, node, on)
    local shade = config_number("text_shade")
    if shade ~= nil then VRFW.host.menu_command(K.TEXT_SHADE, layer, instance, node, on == false and 0 or shade) end
  end

  --- Advanced: Dims mesh `mesh` (crc32) of instance `instance` of layer `layer` (crc32) by the disabled look's shade ([config.disabled_rows] shade, CMND_SET_PRIM_COLOR); `on` false gives it its own colour back. For a row with no gray-out material, such as a move plate. Call only from OnInit, Step or another callback.
  function M.dim_mesh(layer, instance, mesh, on)
    local L = look()
    if L == nil then return end
    local f = on == false and 1 or L.shade
    VRFW.host.menu_command(K.SET_PRIM_COLOR, layer, instance, mesh, f, f, f)
  end

  --- Advanced: Plays the game's refusal sound of a disabled row. Call only from OnInit, Step or another callback.
  function M.refuse()
    local L = look()
    if L ~= nil then VRFW.host.command(K.SND_PLAY_SE, L.sound) end
  end

  -- The declared rows of this VM's menu, read at its first callback.
  local function rows()
    if M.rows == nil then
      M.rows = {}
      local declared = HERE ~= nil and VRFW.host.command(K.VRFW_DISABLED_ROWS, HERE) or nil
      for _, d in ipairs(type(declared) == "table" and declared or {}) do
        local layer = VRFW.name_ids[d.layer]
        M.rows[layer] = M.rows[layer] or {}
        M.rows[layer][d.row] = d
      end
      if next(M.rows) ~= nil then log(HERE, "has declared disabled rows") end
    end
    return M.rows
  end

  local function declared(layer, instance)
    local of_layer = type(layer) == "number" and rows()[VRFW.ids.unsigned(layer)] or nil
    return of_layer ~= nil and of_layer[instance] or nil
  end

  --- Advanced: True when row `instance` of layer `layer` (crc32 ids) is a declared disabled row of this menu. Call only from OnInit, Step or another callback.
  function M.is_disabled(layer, instance)
    return declared(layer, instance) ~= nil
  end

  --- Advanced: The menu_text row id a declaration gives as the reason row `instance` of layer `layer` is disabled, or nil. Call only from OnInit, Step or another callback.
  function M.reason(layer, instance)
    local d = declared(layer, instance)
    return d ~= nil and d.reason or nil
  end

  -- A declared row is painted when its layer instance opens, after the game drew it (the retail menus grey their own
  -- refused rows there).
  VRFW.host.wrap("OnOpenLayer", function(original)
    return function(layer, instance, ...)
      local r = table.pack(original(layer, instance, ...))
      local d = declared(layer, instance)
      if d ~= nil then M.paint(layer, instance, true, d) end
      return table.unpack(r, 1, r.n)
    end
  end, { id = "VRFW.disabled_rows.OnOpenLayer" })

  -- The help bar's text node of the config, read once per VM (false = missing, logged once).
  local help_node = nil
  local function help_text_node()
    if help_node == nil then
      local name = config("help_text_node", "string")[1]
      if type(name) ~= "string" then
        log("ERROR options.toml [config.disabled_rows] lacks help_text_node: help bars stay as the game writes them")
        help_node = false
      else
        help_node = VRFW.name_ids[name]
      end
    end
    return help_node or nil
  end

  -- While a declared row with a reason and a help bar has the focus, the help bar says why it is disabled. The game
  -- writes its own help text for the row in OnChangeFocus; the reason replaces it right after.
  VRFW.host.wrap("OnChangeFocus", function(original)
    return function(layer, ...)
      local r = table.pack(original(layer, ...))
      if type(layer) == "number" and rows()[VRFW.ids.unsigned(layer)] ~= nil
        and VRFW.host.menu_command(K.IS_CTRL_FOCUS_ACTIVE, layer) == true then
        local d = declared(layer, VRFW.host.menu_command(K.FOCUS_INDEX, layer))
        local node = d ~= nil and d.reason ~= nil and d.help_layer ~= nil and help_text_node() or nil
        if node ~= nil then
          local text = VRFW.host.command(K.TEXT_GET, VRFW.crc32(d.reason))
          if type(text) == "string" and text ~= "" then
            VRFW.host.menu_command(K.SET_MENU_TEXT_STRING, VRFW.name_ids[d.help_layer], node, text, 0)
          else
            log("ERROR", HERE, "disabled row", d.key, "names reason", d.reason, "that has no text")
          end
        end
      end
      return table.unpack(r, 1, r.n)
    end
  end, { id = "VRFW.disabled_rows.OnChangeFocus" })

  -- A declared row's confirm only plays the refusal sound; the row keeps the focus and the menu its input.
  VRFW.host.wrap("OnEnter", function(original)
    return function(layer, instance, ...)
      local d = declared(layer, instance)
      if d == nil then return original(layer, instance, ...) end
      M.refuse()
      log(HERE, "refused the confirm of disabled row", d.key)
      return REFUSED
    end
  end, { id = "VRFW.disabled_rows.OnEnter" })
end
