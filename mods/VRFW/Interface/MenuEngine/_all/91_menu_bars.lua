-- lua_patch.scope: every (defines the VRFW_menu_bars_set global other menus call in this one)
-- VRFW menu bars: a screen hides the header and guide bars of the menus under it (their named layers that show) once
-- when it comes up and shows the same layers back once when it goes (docs/framework/card-skins.md «The skin screen»).
-- Each menu hides and restores its own layers inside its own VM, so only layers that were visible come back.
if VRFW.menu_bars == nil then
  local B = {hidden = {}}       -- owner -> the layers this menu hid for it
  --- Advanced: Namespace: hide / show named layers of other menus while a screen is over them.
  VRFW.menu_bars = B

  -- The global name the other menus call (the cross-menu call takes one raw global key).
  local SET = "VRFW_menu_bars_set"

  -- True while instance 0 of `layer` exists, is open and shows in this menu.
  local function shown(layer)
    local C = VRFW.commands
    return VRFW.host.menu_command(C.IS_EXIST_LAYER, layer) == true
      and VRFW.host.menu_command(C.IS_OPEN_LAYER, layer, 0) == true
      and VRFW.host.menu_command(C.IS_LAYER_VISIBLE, layer, 0) == true
  end

  --- Internal: In this menu, hides the given layers that show (hide true) for `owner`, adding them to what it hid for
  --- `owner` (a layer the menu showed again meanwhile is hidden again), or shows back every layer it hid for `owner`
  --- (hide false); answers how many layers this call hid or showed. Called by VRFW.menu_bars.hide / show from another
  --- menu.
  function VRFW_menu_bars_set(owner, hide, ...)
    if hide then
      local hidden, before = B.hidden[owner] or {}, #(B.hidden[owner] or {})
      for _, layer in ipairs({...}) do
        if shown(layer) then
          VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, layer, 0, false)
          hidden[#hidden + 1] = layer
        end
      end
      B.hidden[owner] = hidden
      return #hidden - before
    end
    local hidden = B.hidden[owner] or {}
    for i = #hidden, 1, -1 do
      VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, hidden[i], 0, true)
    end
    B.hidden[owner] = nil
    return #hidden
  end

  -- Calls the set in every existing menu of `menus` once (a menu listed twice is called once); answers the menus
  -- called and how many layers they answered in all.
  local function each(menus, owner, hide, layers)
    local called, seen, count = {}, {}, 0
    for _, menu in ipairs(menus) do
      if not seen[menu] and VRFW.host.menu_command(VRFW.commands.IS_EXIST_MENU_OBJECT, menu) == true then
        seen[menu] = true
        local ok, n = VRFW.host.try_command(VRFW.commands.CROSS_CALL, menu, SET, owner, hide, table.unpack(layers))
        called[#called + 1] = menu
        count = count + ((ok and type(n) == "number") and n or 0)
      end
    end
    return called, count
  end

  --- Advanced: Hides, for `owner` (a name), the layers `layers` (hashes) that show in each existing menu of `menus`
  --- (hashes); answers the menus covered (give them to show) and how many layers were hidden. Call it once when the
  --- screen comes up, and again only after a menu below drew its bars again.
  function B.hide(owner, menus, layers)
    return each(menus, owner, true, layers)
  end

  --- Advanced: Shows back in `menus` (what hide answered) the layers hidden for `owner`; answers how many.
  function B.show(owner, menus)
    local _, count = each(menus, owner, false, {})
    return count
  end
end
