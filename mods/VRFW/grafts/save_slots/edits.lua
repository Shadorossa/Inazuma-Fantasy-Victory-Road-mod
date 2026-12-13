--@section title_menu_inc.StartItemSelectMenuCoroutine.SaveSlots
  if not VRFW.save_slots.before_game_start(n6) then -- EVT save slots: slot screen; false = cancelled, stay on EMPEZAR
    l2 = nil
    return
  end
