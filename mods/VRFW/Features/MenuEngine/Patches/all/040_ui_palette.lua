-- lua_patch.scope: lazy
-- menu_engine: VRFW.ui_palette, the shared matte colours a mod menu tints its own boxes and text with, by role
-- (docs/framework/ui-palette.md; roles in VRFW's options.toml [config.ui_palette]): the served theme's palette colour
-- while the dark theme is on, the role's light colour without a theme.
if VRFW.ui_palette == nil then
  local U = {
    MOD = "VRFW",
    SECTION = "ui_palette.",
    -- the white shapes a role's colour tints (Images/vrfw_ui_flat; no theme recolours them): a square for a plain
    -- quad, a rounded box for a nine-slice plate mesh (the game panel's geometry)
    ATLAS = "#/menu/220_img/vrfw_ui_flat/vrfw_ui_flat.g4tx",
    SQUARE = "vrfw_ui_flat_square",
    CIRCLE = "vrfw_ui_flat_circle",
    ROUND = "vrfw_ui_flat_round",
    -- the rounded box's clear margin round its body, px (its recipe's paste at [20, 20] in Images/vrfw_ui_flat): a box
    -- shows that much inside its quad on every side
    ROUND_MARGIN = 20,
    -- a key every served theme palette has: its answer tells whether the dark theme is served (a role with a dark
    -- colour of its own asks it)
    SERVED_KEY = "bg",
  }
  --- Advanced: The UI palette's config section, atlas, its square, disc and rounded shapes, the rounded one's margin and the palette key that tells the theme is served.
  VRFW.ui_palette = U

  -- role -> { dark = theme palette key or { r, g, b } 0..255, light = { r, g, b } }, read once per VM from the config
  local roles = {}

  -- "#RRGGBB" -> r, g, b (0..255), nil for any other text
  local function parse_hex(text)
    local r, g, b = string.match(type(text) == "string" and text or "", "^#(%x%x)(%x%x)(%x%x)$")
    if r == nil then
      return nil
    end
    return tonumber(r, 16), tonumber(g, 16), tonumber(b, 16)
  end

  -- The config of `role`, nil (logged once) when [config.ui_palette.<role>] lacks it or its light colour is not "#RRGGBB";
  -- a dark value "#RRGGBB" is the role's own dark colour, any other text a theme palette key.
  local function role_of(role)
    local known = roles[role]
    if known ~= nil then
      return known or nil
    end
    local dark = VRFW.host.config_or_warn(U.MOD, U.SECTION .. role .. ".dark", "string")
    local r, g, b = parse_hex(VRFW.host.config_or_warn(U.MOD, U.SECTION .. role .. ".light", "string"))
    if dark == nil or r == nil then
      VRFW.logger.new("VRFW ui_palette").once("role " .. tostring(role), "no role", tostring(role),
        "in [config.ui_palette] (dark = theme palette key or \"#RRGGBB\", light = \"#RRGGBB\")")
      roles[role] = false
      return nil
    end
    local dr, dg, db = parse_hex(dark)
    known = { dark = dr ~= nil and { dr, dg, db } or dark, light = { r, g, b } }
    roles[role] = known
    return known
  end

  --- VRFW.ui_palette.is_dark(): whether the dark theme is on, for a menu whose own pictures differ in each mode. Read
  --- when you paint, never per frame.
  function U.is_dark()
    return type((VRFW.host.command(VRFW.commands.VRFW_THEME_COLOR, U.SERVED_KEY))) == "number"
  end

  --- VRFW.ui_palette.rgb255(role): r, g, b (0..255) of palette role `role` in the mode in force: while the dark theme
  --- is on the served theme's colour (or the role's own dark colour), else the role's light colour; nil for an unknown
  --- role. Read when you paint (a menu's opening or fill), never per frame: a theme change shows from the next paint.
  function U.rgb255(role)
    local spec = role_of(role)
    if spec == nil then
      return nil
    end
    local own = type(spec.dark) == "table"
    local r, g, b = VRFW.host.command(VRFW.commands.VRFW_THEME_COLOR, own and U.SERVED_KEY or spec.dark)
    if type(r) == "number" and own then
      return spec.dark[1], spec.dark[2], spec.dark[3]
    elseif type(r) == "number" then
      return r, g, b
    end
    return spec.light[1], spec.light[2], spec.light[3]
  end

  --- VRFW.ui_palette.rgb(role): r, g, b (0..1) of palette role `role` (VRFW.ui_palette.rgb255), for a material tint
  --- (VRFW.commands.MATERIAL_COLOR); nil for an unknown role.
  function U.rgb(role)
    local r, g, b = U.rgb255(role)
    if r == nil then
      return nil
    end
    return r / 255, g / 255, b / 255
  end

  --- VRFW.ui_palette.contrast(): r, g, b (0..1) of the menus' contrast colour (the row «Contrast colour»): the served
  --- theme's palette key [config.ui_contrast] theme_key, else the stored colour of the row [config.ui_contrast] row;
  --- nil when neither answers. Read when you paint, never per frame.
  function U.contrast()
    local r, g, b = VRFW.host.command(VRFW.commands.VRFW_THEME_COLOR,
      VRFW.host.config_or_warn(U.MOD, "ui_contrast.theme_key", "string"))
    if type(r) == "number" and type(g) == "number" and type(b) == "number" then
      return r / 255, g / 255, b / 255
    end
    -- the row's colour also while its parent row (the theme) is off: a view argument, the stored value comes second
    local v, stored = VRFW.host.command(VRFW.commands.VRFW_OPTION_GET,
      VRFW.host.config_or_warn(U.MOD, "ui_contrast.row", "string"), 0)
    v = type(v) == "number" and v or stored
    if type(v) ~= "number" then
      return nil
    end
    return math.floor(v / 65536) % 256 / 255, math.floor(v / 256) % 256 / 255, v % 256 / 255
  end

  --- VRFW.ui_palette.hex(role): 0xRRGGBB of palette role `role` (VRFW.ui_palette.rgb255), for a text colour
  --- (VRFW.commands.TEXT_COLOUR); nil for an unknown role.
  function U.hex(role)
    local r, g, b = U.rgb255(role)
    if r == nil then
      return nil
    end
    return r * 65536 + g * 256 + b
  end

  --- VRFW.ui_palette.ink(layer, instance, node, role): draws text node `node` of `layer` / `instance` in palette role
  --- `role`'s colour (VRFW.ui_palette.hex through VRFW.commands.TEXT_COLOUR); a nil role puts back the node's own font
  --- colour. Send it after the node's style and text (a menu's opening or fill), never per frame. Answers false for an
  --- unknown role (logged once), else true.
  function U.ink(layer, instance, node, role)
    local rgb = role ~= nil and U.hex(role) or nil
    VRFW.host.menu_command(VRFW.commands.TEXT_COLOUR, layer, instance, node, rgb ~= nil, rgb ~= nil and VRFW.text_colour(rgb) or 0)
    return role == nil or rgb ~= nil
  end
end
