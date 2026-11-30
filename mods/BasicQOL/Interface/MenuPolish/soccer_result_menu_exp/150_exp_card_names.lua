-- BasicQOL post-match experience result: the player cards show no name line.
BasicQOL = BasicQOL or {}
if BasicQOL.exp_card_names == nil then
  local C = VRFW.commands
  local OWNER = "BasicQOL.exp_card_names"
  local E = {
    CARD_LAYER = VRFW.crc32("team00_03_chara_card_for_result"),
    NAME_TEXT = VRFW.crc32("_text_chr01"),
  }
  BasicQOL.exp_card_names = E

  local function hide_name(instance)
    VRFW.host.menu_command(C.TEXT_VISIBLE, E.CARD_LAYER, E.NAME_TEXT, false, instance)
    VRFW.host.menu_command(C.NODE_VISIBLE, E.CARD_LAYER, E.NAME_TEXT, false, instance)
  end

  VRFW.host.wrap_once("OnOpenLayer", OWNER, function(prev, layer, instance, ...)
    local r = table.pack(prev(layer, instance, ...))
    if layer == E.CARD_LAYER then
      hide_name(instance)
    end
    return table.unpack(r, 1, r.n)
  end)

  -- The retail draws every card again after the experience skip.
  VRFW.host.wrap_once("UpdateAllCharaCard", OWNER, function(prev, ...)
    local r = table.pack(prev(...))
    local count = VRFW.host.menu_command(C.GET_CREATE_LAYER_NUM, E.CARD_LAYER)
    for instance = 0, (type(count) == "number" and count or 0) - 1 do
      hide_name(instance)
    end
    return table.unpack(r, 1, r.n)
  end)
end
