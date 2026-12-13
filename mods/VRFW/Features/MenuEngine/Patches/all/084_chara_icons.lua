-- lua_patch.scope: lazy
if VRFW.chara_icons == nil then
  local I = {
    CHARA_INFO = VRFW.commands.GET_CHARA_INFO,     -- CMND_GET_CHARA_INFO (card, field) -> ok, value
    LANG = VRFW.commands.GET_LANGUAGE_CODE,            -- CMND_GET_LANGUAGE_CODE -> the game's language table index
    LOG = VRFW.commands.VRFW_LOG,
    -- the game's language table index -> its folder of the per-language menu atlases
    LANG_DIR = {[0] = "ja", [1] = "en", [2] = "fr", [3] = "es", [4] = "pt", [6] = "de", [7] = "it", [16] = "zh_hant",
      [17] = "zh_hans"},
    POSITION_TEX = (VRFW.atlases.POSITION_ICONS:gsub("<LG>", "%%s")),
    POSITION_SPRITE = "icon_position0%d",
    ELEMENT_TEX = VRFW.atlases.ICON_COMMON,
    ELEMENT_SPRITE = "icon_cmd_type0%d",
    ICON_TYPE = {[1] = 0, [2] = 3, [3] = 2, [4] = 1},   -- card position -> position icon type
    positions = {},              -- card -> answer (false = none)
    elements = {},
    lang = nil,
    told = {},                   -- the missing game functions already logged
  }
  --- Character icons: position and element. Safe at load.
  VRFW.chara_icons = I

  local function crc(s)
    if type(CRC32) == "function" then
      return CRC32(s)
    end
    return nil
  end

  local function info(card, field)
    local ok, v = VRFW.host.command(I.CHARA_INFO, card, field)
    if ok ~= false and type(v) == "number" then
      return v
    end
    return nil
  end

  local function tell(name)
    if I.told[name] then
      return
    end
    I.told[name] = true
    pcall(funcLuaCommand, I.LOG, "VRFW chara_icons " .. name .. " is not in this menu VM: the atlas sprite is used")
  end

  local function lang_dir()
    if I.lang == nil then
      local ok, code = pcall(funcLuaCommand, I.LANG)
      I.lang = ok and I.LANG_DIR[code] or "en"
      pcall(funcLuaCommand, I.LOG, "VRFW chara_icons language folder " .. I.lang)
    end
    return I.lang
  end

  --- VRFW.chara_icons.position_icon(position): the game's position badge of a position value (1 GK, 2 FW, 3 MF, 4 DF, as a card's chara info field 11) as { tex, sprite }, or nil. Safe at load.
  function I.position_icon(position)
    local t = I.ICON_TYPE[position]
    if t == nil then
      return nil
    end
    local sprite
    if type(GetSoccerCharaPositionIconByPosIconType) == "function" then
      local ok, s = pcall(GetSoccerCharaPositionIconByPosIconType, t)
      if ok and type(s) == "number" and s ~= 0 then
        sprite = s
      end
    else
      tell("GetSoccerCharaPositionIconByPosIconType")
    end
    sprite = sprite or crc(string.format(I.POSITION_SPRITE, 4 - t))
    if sprite == nil then
      return nil
    end
    return {tex = string.format(I.POSITION_TEX, lang_dir()), sprite = sprite}
  end

  --- VRFW.chara_icons.position(card): the position icon of a card, or nil. Safe at load.
  function I.position(card)
    if type(card) ~= "number" or card == 0 then
      return nil
    end
    local v = I.positions[card]
    if v == nil then
      v = I.position_icon(info(card, 11)) or false
      I.positions[card] = v
    end
    return v or nil
  end

  --- VRFW.chara_icons.element_sprite(element): the icon sprite the game draws for an element value, or nil. Safe at load.
  function I.element_sprite(element)
    if type(GetElementIcon) == "function" then
      local ok, s = pcall(GetElementIcon, element)
      return (ok and type(s) == "number" and s ~= 0) and s or nil
    end
    tell("GetElementIcon")
    return crc(string.format(I.ELEMENT_SPRITE, element))
  end

  --- VRFW.chara_icons.forget([card]): forgets the cached icons of a card (every card when nil). Safe at load.
  function I.forget(card)
    if card == nil then
      I.positions, I.elements = {}, {}
    else
      I.positions[card], I.elements[card] = nil, nil
    end
  end

  --- VRFW.chara_icons.element(card): the element icon of a card, or nil. Safe at load.
  function I.element(card)
    if type(card) ~= "number" or card == 0 then
      return nil
    end
    local v = I.elements[card]
    if v == nil then
      local el = info(card, 13)
      v = false
      if el ~= nil then
        local sprite
        if type(GetCharaElementIconNameByCharaParamId) == "function" then
          local ok, s = pcall(GetCharaElementIconNameByCharaParamId, card)
          if ok and type(s) == "string" and s ~= "" then
            sprite = crc(s)
          elseif ok and type(s) == "number" and s ~= 0 then
            sprite = s
          end
        else
          tell("GetCharaElementIconNameByCharaParamId")
        end
        if sprite == nil then
          sprite = I.element_sprite((el >= 1 and el <= 4) and el or 0)
        end
        if sprite then
          v = {tex = I.ELEMENT_TEX, sprite = sprite}
        end
      end
      I.elements[card] = v
    end
    return v or nil
  end
end
