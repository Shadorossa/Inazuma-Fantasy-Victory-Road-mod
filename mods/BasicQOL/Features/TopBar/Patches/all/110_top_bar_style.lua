-- lua_patch.scope: lazy

-- BasicQOL top bar style: the hooks VRFW's top bar asks the styling mod for (docs/framework/top-bar.md): the open
-- button's hint, the dropdown labels, when the rank plate hides, and the gate of the route board's START menu.
BasicQOL = BasicQOL or {}
if BasicQOL.top_bar == nil then
  local crc32 = VRFW.crc32
  local C = VRFW.commands
  local Page = BasicQOL.page
  local TB = {
    -- The route board menus whose START menu shows the bar (Features/TopBar/top_bar.toml, host kizuna_town_mainmenu).
    BOARD_MENUS = { crc32("vs_route_town_menu"), crc32("vs_route_town_menu_future"), crc32("vs_route_town_menu_future_clear"),
                    crc32("vs_route_town_menu_victory") },
    HINT_LAYER = crc32("vrfw_topbar_hint"),
    LABEL_LAYER = crc32("vrfw_topbar_drop_label"),
    HINT_TEXT = "basicqol_topbar_open",
    -- The hint sits this far left of the open icon's centre (half the icon).
    HINT_GAP = 17,
    -- The rank plate hides while one of these layers shows (the template list over the hub).
    RANK_HIDE_WITH = { crc32("mainmenu90_31_doc_item") },
  }
  BasicQOL.top_bar = TB

  --- BasicQOL.top_bar.on_board(): true while a route board menu exists (the gate of its START menu's bar).
  function TB.on_board()
    for _, menu in ipairs(TB.BOARD_MENUS) do
      if VRFW.host.menu_command(C.IS_EXIST_MENU_OBJECT, menu) == true then
        return true
      end
    end
    return false
  end

  -- Moves instance `i` of `layer` off the screen and hides it.
  local function hide(layer, i)
    VRFW.host.menu_command(C.SET_LAYER_VISIBLE, layer, i, false)
    VRFW.host.menu_command(C.SET_LAYER_LOCAL_POS, layer, Page.OFF_SCREEN[1], Page.OFF_SCREEN[2], 0, i)
  end

  -- Writes `text` on instance `i` of `layer` (the back button's text box without its plates) at scale `s`, its left
  -- edge at x and its middle at y.
  local function label(layer, i, text, x, y, s)
    local T = Page.TXT
    for _, m in ipairs(T.MESHES) do
      VRFW.host.menu_command(C.SET_MESH_VISIBLE, layer, m, false, i)
    end
    VRFW.host.menu_command(C.SET_MENU_TEXT_STRING, layer, T.NODE, text, i)
    VRFW.host.menu_command(C.SET_LAYER_LOCAL_SCALE, layer, s, s, 1, i)
    VRFW.host.menu_command(C.SET_LAYER_LOCAL_POS, layer, x + Page.box_width() * s, -y - T.MID_Y * s, 0, i)
    VRFW.host.menu_command(C.SET_LAYER_VISIBLE, layer, i, true)
  end

  -- The instance counts of this menu's layers, kept once the layer is created (a bar Draw asks them for every label).
  local created = {}

  -- The count of instances of `layer` in this menu (0 when it has none yet: asked again).
  local function instances(layer)
    local n = created[layer]
    if n == nil then
      n = VRFW.host.menu_command(C.GET_CREATE_LAYER_NUM, layer)
      if type(n) ~= "number" or n <= 0 then
        return 0
      end
      created[layer] = n
    end
    return n
  end

  -- The hint's text, read once in this menu's Lua state (a bar Draw asks for it on every draw).
  local hint_text = nil

  --- VRFW.top_bar_hint(menu, x, y, on): the open button's hint left of the icon at (x, y), or hidden.
  function VRFW.top_bar_hint(menu, x, y, on)
    if instances(TB.HINT_LAYER) <= 0 then
      return
    end
    hint_text = hint_text or VRFW.host.text(TB.HINT_TEXT)
    local text = hint_text
    if not on or text == "" or type(Page.box_width()) ~= "number" then
      hide(TB.HINT_LAYER, 0)
      return
    end
    label(TB.HINT_LAYER, 0, text, x - TB.HINT_GAP, y, 1)
  end

  --- VRFW.top_bar_drop_label(menu, i, text, x, y, on, sel, maxw): the label of dropdown row `i`, shrunk to `maxw`.
  function VRFW.top_bar_drop_label(menu, i, text, x, y, on, sel, maxw)
    if i < 1 or i > instances(TB.LABEL_LAYER) then
      return
    end
    local idx = i - 1
    if not on or type(text) ~= "string" or type(Page.box_width()) ~= "number" then
      hide(TB.LABEL_LAYER, idx)
      return
    end
    local s = 1
    if type(maxw) == "number" and maxw > 0 then
      local w = VRFW.host.menu_command(C.GET_MENU_TEXT_RECT_SIZE, TB.LABEL_LAYER, 0, Page.TXT.NODE, text)
      if type(w) == "number" and w > maxw then s = maxw / w end
    end
    label(TB.LABEL_LAYER, idx, text, x, y, s)
  end

  --- VRFW.top_bar_rank_hide(menu): true while a layer that covers the rank plate shows on `menu`.
  function VRFW.top_bar_rank_hide(menu)
    for _, layer in ipairs(TB.RANK_HIDE_WITH) do
      local open = VRFW.host.command(C.IS_OPEN_MENU_OBJECT, menu, layer)
      if open ~= nil and open ~= false and open ~= 0 and VRFW.host.menu_command(C.IS_LAYER_VISIBLE, layer, 0) == true then
        return true
      end
    end
    return false
  end
end
