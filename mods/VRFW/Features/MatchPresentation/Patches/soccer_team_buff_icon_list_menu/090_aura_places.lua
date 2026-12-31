--- Internal: the team buff row shows every player whose aura runs (soccer_team_buff_icon_list_menu).
-- Retail UpdateAuraBuffCharaIcon gathers at most three entries in a list written in its body, whatever the number of
-- icons the menu has. This is the same update for as many entries as the icon layer has instances
-- (Menus/aura_row_places.toml). It fills the retail list itself, which UpdateAuraActiveTimeGauge and other scripts read,
-- and the retail count of shown icons, which places the tiles after them.
do
  local ICON = VRFW.crc32("soccer00_53_aura_buff_chara_icon")
  local RING = VRFW.crc32("soccer00_54_aura_recast_gauge")
  local RING_SLOT = VRFW.crc32("icon_aura_dmy01")
  local FACE_MESH = VRFW.crc32("_icon_chr_aura_dmy01")
  local FACE_SLOT = VRFW.crc32("icon_chr_aura_dmy01")
  local RING_ATLAS = VRFW.crc32("#/menu/200_icon/15_icon_common/<LG>/icon_common.g4tx")
  local NO_ICON = VRFW.crc32("icon_sp_area05")   -- the game's sprite of an aura type without an icon
  local LAST_PLACE = 28
  local STEP = 68                                -- the game's step between two tiles
  -- The upvalues of the retail function: the list of entries, the team and the number of shown icons.
  local LIST, TEAM, SHOWN = 1, 3, 4

  local retail = rawget(_ENV, "UpdateAuraBuffCharaIcon")
  local debug_library = VRFW.debug
  local list = nil
  if type(retail) == "function" and debug_library ~= nil then
    local _, first = debug_library.getupvalue(retail, LIST)
    local _, team = debug_library.getupvalue(retail, TEAM)
    local _, shown = debug_library.getupvalue(retail, SHOWN)
    if type(first) == "table" and type(first[1]) == "table" and first[1].auraCharaHdl ~= nil
      and type(team) == "number" and type(shown) == "number" then
      list = first
    end
  end

  -- The entries of the team's players whose aura runs, at most one per place of the list.
  local function running()
    local _, team = debug_library.getupvalue(retail, TEAM)
    local found = {}
    for place = 0, LAST_PLACE do
      local _, handle = VRFW.host.command(VRFW.commands.SOCCER_TEAM_PLAYER, team, place, true)
      local ok, aura = GetSoccerCharaInfo(handle, VRFW.soccer_chara_info.AURA)
      if ok and aura ~= 0 then
        found[#found + 1] = { handle = handle, aura = aura }
        if #found == #list then
          break
        end
      end
    end
    return found
  end

  -- Draws the face of `handle` and the icon of its aura on place `instance`.
  local function draw(instance, handle, aura)
    local kind = ConvertAuraAttrToAuraType(aura)
    local sprite = GetSkillAuraCategoryIcon(kind)
    if sprite == 0 then
      sprite = NO_ICON
    end
    VRFW.host.menu_command(VRFW.commands.SET_SPRITE, RING, RING_ATLAS, sprite, RING_SLOT, 0, instance)
    SwapLayerFaceIconTexBySoccerCharaHdl(handle, ICON, instance, FACE_MESH, FACE_SLOT, nil, 1, true, true, true, false,
      IsAuraSkillMetamorphosed(kind))
  end

  local function update()
    local found = running()
    debug_library.setupvalue(retail, SHOWN, #found)
    for n, entry in ipairs(list) do
      local instance = n - 1
      local now = found[n] or { handle = 0, aura = 0 }
      if entry.auraCharaHdl ~= now.handle or entry.auraAttr ~= now.aura then
        entry.auraCharaHdl, entry.auraAttr = now.handle, now.aura
        VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, ICON, instance, found[n] ~= nil)
        VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, RING, instance, found[n] ~= nil)
        draw(instance, now.handle, now.aura)
      end
      VRFW.host.menu_command(VRFW.commands.SET_LAYER_LOCAL_POS, ICON, STEP * instance, 0, 0, instance)
    end
  end

  if list == nil then
    VRFW.logger.new("VRFW aura places")("the retail aura list was not found: the row shows three auras at most")
  else
    -- one entry per icon before the layers are set up: the retail setup clears the entry of its instance
    VRFW.host.wrap_once("OnInit", "VRFW.aura_places", function(previous, ...)
      previous(...)
      for n = #list + 1, tonumber(VRFW.host.menu_command(VRFW.commands.GET_CREATE_LAYER_NUM, ICON)) or 0 do
        list[n] = { auraCharaHdl = 0, auraAttr = 0 }
      end
    end)
    _ENV.UpdateAuraBuffCharaIcon = update
  end
end
