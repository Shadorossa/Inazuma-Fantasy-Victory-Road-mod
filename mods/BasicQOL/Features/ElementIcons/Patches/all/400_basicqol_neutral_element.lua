-- lua_patch.scope: wraps GetCharaElementIconNameByCharaStHdl GetCharaElementIconNameByCharaParamId GetSoccerCharaElementIcon GetElementIcon GetSkillElementGaijiTexture SetupSpecialSkillInfoElementIcon GetElementIconTexture SetupElementIcon SetCommandIconTexture

-- BasicQOL neutral element: element 0 / 5 characters and element 5 moves show the neutral icon. The include grafts
-- (basicqol_neutral_element) mark which retail includes this script holds; their icon functions are wrapped here.
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if BasicQOL.neutral_element == nil then
  local N = {
    ICON = VRFW.crc32("icon_cmd_type00"),
    ICON_ON = VRFW.crc32("icon_cmd_on_type00"),
    GAIJI = "[$gaiji_cmd_type00]",
    -- a player's element is field 8 of his character status
    ELEMENT_FIELD = 8,
    -- the element of a move
    MOVE_ELEMENT_FIELD = 7,
    MOVE_ELEMENT = 5,
    ICON_COMMON_LANG = VRFW.crc32("#/menu/200_icon/15_icon_common/<LG>/icon_common.g4tx"),
    ICON_COMMON = VRFW.crc32(VRFW.chara_icons.ELEMENT_TEX),
    -- the large element icon slot of the match menus
    LARGE_SLOT = 2119853747,
    SLOT = VRFW.crc32("icon_cmd_type_dmy01"),
    TYPE_SLOT = VRFW.crc32("icon_type_dmy01"),
    MESHES = { VRFW.crc32("_icon_cmd_type_dmy01"), VRFW.crc32("_icon_cmd_type_base01") },
  }
  BasicQOL.neutral_element = N

  --- BasicQOL.neutral_element.is_neutral(element): whether a player's element draws the neutral icon.
  function N.is_neutral(element)
    return element == 0 or element == N.MOVE_ELEMENT
  end

  local OWNER = "BasicQOL.neutral_element"

  -- soccer_common: cards, plates and lists
  local function wrap_soccer_common()
    VRFW.host.wrap_once("GetCharaElementIconNameByCharaStHdl", OWNER, function(prev, a1, ...)
      local r = prev(a1, ...)
      if r == 0 and a1 ~= nil and a1 ~= 0 and not IsInvalidSoccerCharaHdl(a1)
          and N.is_neutral(funcLuaCommand(VRFW.commands.CHARA_STATUS, a1, N.ELEMENT_FIELD)) then
        return N.ICON
      end
      return r
    end)
    VRFW.host.wrap_once("GetCharaElementIconNameByCharaParamId", OWNER, function(prev, a1, ...)
      local r = prev(a1, ...)
      if r == 0 and a1 ~= nil and a1 ~= 0 then
        local ok, el = funcLuaCommand(VRFW.commands.GET_CHARA_INFO, a1, 13)
        if ok and N.is_neutral(el) then
          return N.ICON
        end
      end
      return r
    end)
    VRFW.host.wrap_once("GetSoccerCharaElementIcon", OWNER, function(prev, a1, ...)
      local r = prev(a1, ...)
      if r == 0 then
        local ok, el = GetSoccerCharaParamBySoccerHdl(a1, N.ELEMENT_FIELD)
        if ok ~= false and N.is_neutral(el) then
          return N.ICON
        end
      end
      return r
    end)
    VRFW.host.wrap_once("GetElementIcon", OWNER, function(prev, a1, ...)
      if a1 == N.MOVE_ELEMENT then
        return N.ICON
      end
      return prev(a1, ...)
    end)
    VRFW.host.wrap_once("GetSkillElementGaijiTexture", OWNER, function(prev, a1, ...)
      if a1 == N.MOVE_ELEMENT then
        return N.GAIJI
      end
      return prev(a1, ...)
    end)
    VRFW.host.wrap_once("SetupSpecialSkillInfoElementIcon", OWNER, function(prev, a1, a2, a3, a4, ...)
      local r = table.pack(prev(a1, a2, a3, a4, ...))
      local ok, el = funcLuaCommand(VRFW.commands.GET_SOCCER_SKILL_INFO, a3, N.MOVE_ELEMENT_FIELD)
      if ok and el == N.MOVE_ELEMENT then
        funcLuaMenuCommand(VRFW.commands.SET_SPRITE, a1, N.ICON_COMMON_LANG, N.ICON, a4 or N.SLOT, 0, a2)
        for _, mesh in ipairs(N.MESHES) do
          funcLuaMenuCommand(VRFW.commands.SET_MESH_VISIBLE, a1, mesh, true, a2)
        end
      end
      return table.unpack(r, 1, r.n)
    end)
  end

  -- shop_inc: shop, office and bank lists (the retail answer for 0 / 5 is nil: a reused row kept a stale icon)
  local function wrap_shop()
    VRFW.host.wrap_once("GetElementIconTexture", OWNER, function(prev, a1, ...)
      if N.is_neutral(a1) then
        return N.ICON
      end
      return prev(a1, ...)
    end)
  end

  -- soccer_command_battle_menu_inc: the match command menus
  local function wrap_command_battle()
    VRFW.host.wrap_once("SetupElementIcon", OWNER, function(prev, a1, a2, a3, a4, ...)
      local r = table.pack(prev(a1, a2, a3, a4, ...))
      local ok, el = GetSoccerCharaParamBySoccerHdl(a3, N.ELEMENT_FIELD)
      if ok ~= false and N.is_neutral(el) then
        funcLuaMenuCommand(VRFW.commands.SET_SPRITE, a1, N.ICON_COMMON, N.ICON, a4 and N.TYPE_SLOT or N.LARGE_SLOT, 0, a2)
      end
      return table.unpack(r, 1, r.n)
    end)
    VRFW.host.wrap_once("SetCommandIconTexture", OWNER, function(prev, a1, a2, a3, a4, ...)
      if a3 == N.MOVE_ELEMENT then
        funcLuaMenuCommand(VRFW.commands.SET_SPRITE, a1, N.ICON_COMMON, a4 and N.ICON_ON or N.ICON, N.SLOT, 0, a2)
        return
      end
      return prev(a1, a2, a3, a4, ...)
    end)
  end

  local includes = type(BasicQOL.neutral_element_includes) == "table" and BasicQOL.neutral_element_includes or {}
  if includes.soccer_common then
    wrap_soccer_common()
  end
  if includes.shop_inc then
    wrap_shop()
  end
  if includes.command_battle_inc then
    wrap_command_battle()
  end
end
