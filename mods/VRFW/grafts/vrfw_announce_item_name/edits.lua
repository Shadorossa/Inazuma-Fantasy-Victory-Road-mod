--@section announce_log.GetItemText.VrfwAnnounceItemName
  s = funcLuaCommand(VRFW.commands.TEXT_LOCALIZE_CONVERT, s, VRFW.item_name_convert_mode(a2, 0), a2, a3) -- VRFW vrfw_announce_item_name

--@section announce_log.GetItemNoRareText.VrfwAnnounceItemName
  s = funcLuaCommand(VRFW.commands.TEXT_LOCALIZE_CONVERT, s, VRFW.item_name_convert_mode(a2, 1), a2, a3) -- VRFW vrfw_announce_item_name
