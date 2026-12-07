-- lua_patch.scope: lazy

-- VRFW.menu_veil: whole menus taken off the screen and brought back as one set (docs/framework/menu-veil.md). The
-- veil is its own bit of every layer instance's hide mask: a screen's own shows and hides go on under it untouched,
-- and lifting it brings back exactly what each instance showed before.
if VRFW.menu_veil == nil then
  local N = {}
  local VEIL = VRFW.commands.VRFW_MENU_VEIL

  local function each(menus, on)
    local touched = 0
    for _, menu in ipairs(menus) do
      local id = type(menu) == "string" and VRFW.crc32(menu) or menu
      local ok, n = pcall(funcLuaCommand, VEIL, id, on and 1 or 0)
      n = ok and tonumber(n) or 0
      if n > 0 then touched = touched + n end
    end
    return touched
  end

  --- VRFW.menu_veil.hide(menus): every layer instance of each menu of `menus` (names or name hashes) is not drawn; the menus keep running (Step, input, their own shows and hides). Returns the layer instances veiled. Call only from OnInit, Step or another callback.
  function N.hide(menus)
    if VEIL == nil or type(menus) ~= "table" then return 0 end
    return each(menus, true)
  end

  --- VRFW.menu_veil.show(menus): lifts the veil of each menu of `menus`: every instance is drawn again exactly as its own state says. Returns the layer instances unveiled. Call only from OnInit, Step or another callback.
  function N.show(menus)
    if VEIL == nil or type(menus) ~= "table" then return 0 end
    return each(menus, false)
  end

  --- Menu veil: VRFW.menu_veil.hide and VRFW.menu_veil.show. Safe at load.
  VRFW.menu_veil = N
end
