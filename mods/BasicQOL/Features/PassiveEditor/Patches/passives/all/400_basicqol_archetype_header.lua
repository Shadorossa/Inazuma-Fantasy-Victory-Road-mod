-- lua_patch.scope: lazy

-- BasicQOL double archetype header: a player whose archetype slots hold two different archetypes shows the second one
-- beside the first on a player header (docs/mods/basicqol.md, B13). A header host of any mod may declare the piece
-- `action = { lua = "BasicQOL.archetype_header.piece" }`.
BasicQOL = BasicQOL or {}
if BasicQOL.archetype_header == nil then
  local crc32 = VRFW.crc32
  local C = VRFW.commands
  local H = {
    ICON_ATLAS = crc32("#/menu/200_icon/15_icon_common/icon_common.g4tx"),
    -- The header's lock icon quad and its texture slot hold the second archetype.
    SECOND_MESH = crc32("_icon_lock_status01"),
    SECOND_SLOT = crc32("icon_lock_status01"),
    -- The game's «no archetype» number, and the highest archetype number a declaration may hold.
    NO_ARCHETYPE = 6,
    MAX_ARCHETYPE = 63,
  }
  BasicQOL.archetype_header = H

  local function is_archetype(n)
    return type(n) == "number" and n >= 0 and n <= H.MAX_ARCHETYPE and n ~= H.NO_ARCHETYPE
  end

  --- BasicQOL.archetype_header.double(handle): the first and second archetype of a player with two, or nil.
  function H.double(handle)
    if type(handle) ~= "number" or handle == 0 then
      return nil
    end
    local got, _, first, second = VRFW.host.command(C.VRFW_PASSIVE_CONFIG_INFO, handle)
    if got ~= true or not is_archetype(first) or not is_archetype(second) or first == second then
      return nil
    end
    return first, second
  end

  --- BasicQOL.archetype_header.draw_second(layer, instance, handle): draws the second archetype's icon on a header; true when drawn.
  function H.draw_second(layer, instance, handle)
    local shown_icon = rawget(_ENV, "GetBuildTypeIconTextureNameByCharaStHdl")
    if type(shown_icon) == "function" then
      local ok, sprite = pcall(shown_icon, handle)
      if ok and sprite == 0 then
        return false   -- The header shows no archetype at all (a coach, a manager).
      end
    end
    local _, second = H.double(handle)
    local icon_of = rawget(_ENV, "GeTeamBuffBuildTypeIconTextureName")
    if second == nil or type(icon_of) ~= "function" then
      return false
    end
    local ok, sprite = pcall(icon_of, second)
    if not ok or type(sprite) ~= "number" or sprite == 0 then
      return false
    end
    VRFW.host.menu_command(C.SET_SPRITE, layer, H.ICON_ATLAS, sprite, H.SECOND_SLOT, 0, instance or 0)
    VRFW.host.menu_command(C.SET_MESH_VISIBLE, layer, H.SECOND_MESH, true, instance or 0)
    return true
  end

  --- BasicQOL.archetype_header.piece(phase, context): the header piece; on "fill" it draws the second archetype of context.hdl.
  function H.piece(phase, context)
    if phase == "fill" and type(context) == "table" then
      H.draw_second(context.layer, context.inst, context.hdl)
    end
    return 0
  end
end
