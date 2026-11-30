VRFW.host.wrap_once("GetElementIcon", "BasicQOL.neutral_element_item_use", function(prev, a1, ...)
  if BasicQOL.neutral_element.is_neutral(a1) then
    return @crc:icon_cmd_type00@
  end
  return prev(a1, ...)
end)
