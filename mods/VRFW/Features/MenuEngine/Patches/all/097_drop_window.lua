-- lua_patch.scope: lazy
-- VRFW.drop_window: the game's own «Drop Rate» window (vs_route_town_drop_rate_list_menu) over any menu, for any row of
-- the match table (docs/framework/drop-window.md). The window's half (its class keys and its button guide) is
-- Features/Chronicle/Patches/vs_route_town_drop_rate_list_menu/. Functions only: no engine call at load time.
if VRFW.drop_window == nil then
  local W = {}
  --- Advanced: Library: the game's «Drop Rate» window for a match: total(game, class), open(spec), closed().
  VRFW.drop_window = W

  local crc = VRFW.crc32
  local WINDOW = crc("vs_route_town_drop_rate_list_menu")
  local GUIDE, GUIDE_KEYS = crc("mainmenu01_06_base_button_guide"), crc("mainmenu01_07_button_guide")
  local RETURN_ARROW = crc("mainmenu01_10_return_arrow_button_guide")
  local ARROW_PRIORITY = 890         -- over the window, as its retail opener puts it
  local APPEAR_FRAMES = 60           -- a window that has not come by then never will
  local open = nil                   -- { menu, guide, priorities, seen, frames } while the window is up

  local function menu(...)
    return VRFW.host.menu_command(...)
  end

  --- VRFW.drop_window.total(game, class): how many different things the window lists for that row of the match table; 0 = none. Call only from OnInit, Step or another callback.
  function W.total(game, class)
    local total = VRFW.host.command(VRFW.commands.VRFW_DROP_LIST_OF, game, class, 0, 0)
    return type(total) == "number" and total or 0
  end

  -- The draw priorities of the guide's layers, which the window raises over itself and leaves there.
  local function priorities(guide)
    local list = {}
    for _, layer in ipairs({ GUIDE, GUIDE_KEYS, RETURN_ARROW }) do
      local count = menu(VRFW.commands.GET_CREATE_LAYER_NUM, layer, guide)
      for inst = 0, (type(count) == "number" and count or 0) - 1 do
        local priority = menu(VRFW.commands.GET_DRAW_PRIORITY, layer, inst, guide)
        if type(priority) == "number" then
          list[#list + 1] = { layer, inst, priority }
        end
      end
    end
    return list
  end

  --- VRFW.drop_window.open(spec): opens the window over menu `spec.menu` (its id), whose input goes off until `closed()`
  --- answers true. `spec.game`, `spec.class` = the row of the match table; `spec.classes` = the classes L1 / R1 change
  --- between (nil = that one only); `spec.guide` = the menu whose button guide the window writes. Answers false while one
  --- is up. Call only from OnInit, Step or another callback.
  function W.open(spec)
    if open ~= nil then
      return false
    end
    local P, K = VRFW.param, VRFW.menu_keys
    open = { menu = spec.menu, guide = spec.guide, priorities = priorities(spec.guide), seen = false, frames = 0 }
    VRFW.menu_input.set(spec.menu, false)
    menu(VRFW.commands.GUIDE_TEXTS, spec.guide, GUIDE, {}, {}, {}, {}, {})
    menu(VRFW.commands.SET_DRAW_PRIORITY, RETURN_ARROW, 0, ARROW_PRIORITY, true, spec.guide)
    local mask = 0
    for _, class in ipairs(spec.classes or { spec.class }) do
      mask = mask + 2 ^ class
    end
    P.replace(K.DROP_WINDOW_GAME, spec.game)
    P.replace(K.DROP_WINDOW_CLASS, spec.class)
    P.replace("VRFW.DropWindow.Guide", spec.guide)
    P.replace("VRFW.DropWindow.Classes", mask)
    VRFW.host.command(VRFW.commands.SND_PLAY_SE, VRFW.name_ids.sy0000)
    VRFW.host.command(VRFW.commands.OPEN_MENU_OBJECT, WINDOW)
    return true
  end

  --- VRFW.drop_window.closed(): asked in every Step from `open` on; true once, when the window has gone: the menu has its input and its guide's draw priorities again, and writes its guide. Call only from Step.
  function W.closed()
    if open == nil then
      return false
    end
    open.frames = open.frames + 1
    if VRFW.opened_menu.shown(WINDOW) then
      open.seen = true
      return false
    elseif not open.seen and open.frames < APPEAR_FRAMES then
      return false
    end
    local was = open
    open = nil
    for _, p in ipairs(was.priorities) do
      menu(VRFW.commands.SET_DRAW_PRIORITY, p[1], p[2], p[3], true, was.guide)
    end
    VRFW.menu_input.set(was.menu, true)
    return true
  end
end
