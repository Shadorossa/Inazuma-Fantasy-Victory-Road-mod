-- The own passive page: the game's sixth sense page shows the item of equip slot 9 and stays empty without one, so the
-- player's own passive (VRFW's custom passive slot) is drawn on it after the game: its name in the title bar, its
-- effect text, its effect icon and the passive's own icon, as CharacterReforged drew it.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}

if VictoryRoadDeluxe.own_passive_page == nil then
  local P = {
    -- The screens that show the sixth sense page of a player (the shop passes its own items and keeps the game's).
    STEMS = {"personal_plate_menu", "personal_plate_menu_for_mode_change", "team_dock_formation_menu", "soccer_formation_menu"},
    PAGE = "VRFW.SixthSense",     -- the player page this part draws on (VRFW.player_pages)
    OWNER = "VictoryRoadDeluxe.own_passive_page",
    -- The page's nodes (the ones the game's UpdateSixSenseLayerInfo sets): the filled page, the empty page, the title
    -- bar's text, the effect text, the state animation (frame 2 = an open slot) and the effect icon's slot.
    CONTENT = VRFW.crc32("_pos_base01"),
    EMPTY = VRFW.name_ids._pos_blank01,           -- _pos_blank01
    TITLE = VRFW.name_ids._text_sixth01,
    EFFECT = VRFW.crc32("_text_flavor01"),
    STATE_ANIME = VRFW.crc32("lock"),
    OPEN_FRAME = 2,
    ICON_SLOT = VRFW.name_ids.passive_teambuff_icon_dmy01,
    -- (passive id, 0) -> has, the passive's description: "[CPASSIVE01]name[C]\n effect".
    PASSIVE_TEXT = VRFW.commands.PASSIVE_DESCRIPTION,
    -- The slot's own name (Features/OwnPassive/own_passive.toml), the title of a passive without a name line.
    SLOT_NAME = 1901464137,
    NAME_LINE = "^%[CPASSIVE01%]([^%[]*)%[C%]$",
    VALUE_TAG = "VALUE",
    INFO_EFFECT = 0,              -- CMND_GET_PASSIVE_SKILL_INFO field: the effect id
    INFO_VALUE = 1,               -- CMND_GET_PASSIVE_SKILL_INFO field: the effect value
  }
  VictoryRoadDeluxe.own_passive_page = P

  local function command(...)
    return VRFW.host.command(...)
  end

  local function menu(...)
    return VRFW.host.menu_command(...)
  end

  -- The player's own passive (game passive id), 0 when he has none.
  function P.own_passive(hdl)
    if type(hdl) ~= "number" or hdl == 0 then
      return 0
    end
    local passive = command(VRFW.commands.VRFW_OWN_PASSIVE, hdl)
    return type(passive) == "number" and passive or 0
  end

  -- The passive's description with its value tag filled ("" when it has none).
  function P.description(passive)
    local has, text = command(P.PASSIVE_TEXT, passive, 0)
    if has ~= true or type(text) ~= "string" then
      return ""
    end
    if string.find(text, P.VALUE_TAG, 1, true) then
      local value = command(VRFW.commands.GET_PASSIVE_SKILL_INFO, P.INFO_VALUE, passive)
      local filled = type(value) == "number" and command(VRFW.commands.TEXT_FILL_VALUE, text, P.VALUE_TAG, value) or nil
      if type(filled) == "string" then
        text = filled
      end
    end
    return text
  end

  -- A description split at its first line break into the name line's name (nil without one) and the effect text.
  function P.split(text)
    local at, size = string.find(text, "\\n", 1, true), 2
    local newline = string.find(text, "\n", 1, true)
    if newline ~= nil and (at == nil or newline < at) then
      at, size = newline, 1
    end
    if at == nil then
      return nil, text
    end
    local name = string.match(string.sub(text, 1, at - 1), P.NAME_LINE)
    if name == nil or name == "" then
      return nil, text
    end
    return name, string.sub(text, at + size)
  end

  -- The passive's effect id (0 = none).
  function P.effect_id(passive)
    local has, effect = command(VRFW.commands.PASSIVE_EFFECT, passive)
    if has and type(effect) == "number" then
      return effect
    end
    local info = command(VRFW.commands.GET_PASSIVE_SKILL_INFO, P.INFO_EFFECT, passive)
    return type(info) == "number" and info or 0
  end

  -- Draws the passive's own icon (CMND_VRFW_PASSIVE_ICON) over the effect icon; true when it has one.
  function P.icon(layer, passive)
    local name = command(VRFW.commands.VRFW_PASSIVE_ICON, passive)
    if type(name) ~= "string" or name == "" then
      return false
    end
    local has, atlas, sprite = command(VRFW.commands.VRFW_IMAGE_ICON, name)
    if has ~= true or type(atlas) ~= "number" or type(sprite) ~= "number" then
      return false
    end
    menu(VRFW.commands.SET_SPRITE, layer, atlas, sprite, P.ICON_SLOT, 0, 0)
    return true
  end

  -- Fills page `layer` (instance 0) with the own passive of player `hdl`; nothing for a player without one.
  function P.fill(layer, hdl)
    local passive = P.own_passive(hdl)
    if passive == 0 or menu(VRFW.commands.IS_EXIST_LAYER, layer) ~= true then
      return
    end
    local name, effect = P.split(P.description(passive))
    if name == nil then
      name = VRFW.host.text(P.SLOT_NAME)
    end
    menu(VRFW.commands.NODE_VISIBLE, layer, P.CONTENT, true, 0)
    menu(VRFW.commands.NODE_VISIBLE, layer, P.EMPTY, false, 0)
    menu(VRFW.commands.SET_MENU_TEXT_STRING, layer, P.TITLE, name, 0)
    menu(VRFW.commands.SET_MENU_TEXT_STRING, layer, P.EFFECT, effect, 0)
    menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, layer, P.EFFECT, true, 0)
    if type(SwapSixSenseSkillEffectIcon) == "function" then
      pcall(SwapSixSenseSkillEffectIcon, layer, 0, P.effect_id(passive))
    end
    P.icon(layer, passive)
    menu(VRFW.commands.PLAY_ANIME_TYPE, layer, 0, P.STATE_ANIME, P.OPEN_FRAME)
  end

  -- The sixth sense page carries the own passive of a player who has one: a screen that hides the page's retail
  -- content keeps it for him (VRFW.player_pages.has_content).
  VRFW.player_pages.add_content(P.PAGE, P.OWNER, function(hdl)
    return P.own_passive(hdl) ~= 0
  end)

  -- The game's page first; the player's own slot (no explicit item) then shows his own passive.
  for _, stem in ipairs(P.STEMS) do
    VRFW.host.on(stem, "UpdateSixSenseLayerInfo", { id = "VictoryRoadDeluxe.own_passive_page", phase = "around",
      fn = function(update, layer, hdl, item, ...)
        local r = table.pack(update(layer, hdl, item, ...))
        if item == nil or item == 0 then
          pcall(P.fill, layer, hdl)
        end
        return table.unpack(r, 1, r.n)
      end })
  end
end
