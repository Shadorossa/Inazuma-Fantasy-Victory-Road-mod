VRFW.host.wrap_once("GetElementIconTextureName", "BasicQOL.neutral_element_param", function(prev, a1, ...)
  local r = prev(a1, ...)
  if r == 0 and a1 ~= nil and a1 ~= 0 then
    local ok, el = funcLuaCommand(@crc:CMND_GET_CHARA_INFO@, a1, 13)
    if ok and BasicQOL.neutral_element.is_neutral(el) then
      return @crc:icon_cmd_type00@
    end
  end
  return r
end)
