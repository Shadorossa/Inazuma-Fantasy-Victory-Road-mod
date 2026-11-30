VRFW.host.wrap_once("GetCharaElementIconName", "BasicQOL.neutral_element_formation", function(prev, a1, ...)
  local r = prev(a1, ...)
  if r == 0 and a1 ~= nil and a1 ~= 0 then
    local el = funcLuaCommand(VRFW.commands.CHARA_STATUS, a1, BasicQOL.neutral_element.ELEMENT_FIELD)
    if BasicQOL.neutral_element.is_neutral(el) then
      return @crc:icon_cmd_type00@
    end
  end
  return r
end)
