-- lua_patch.scope: lazy
-- VRFW.spirit_list_view (docs/framework/spirit-list-view.md): a mod's view of its own cards in the retail spirit list.
-- The team dock's «Espíritu» row opens soccer_summon_menu, whose list the game builds from the spirit stock; while a
-- view is open the list holds the view's cards (Scripts/spirit_list_view.lua) and the screen only shows them. A mod
-- registers its view in the dock's VM (the row's name and help) and in the summon menu's VM (its cards and title).
if VRFW.spirit_list_view == nil then
  local V = { views = {} }

  local log = VRFW.logger.new("VRFW.spirit_list_view")

  --- Advanced: Registers a view in this VM (a second registration of the same id replaces it); answers true, or false, why.
  -- spec.id is "<Mod>.<name>"; spec.when() says at each use whether the view exists (default: always).
  -- Dock VM: spec.row_name / spec.row_help are the text ids the «Espíritu» row shows; while the view exists the row stays
  -- even when the spirit screens are hidden ([VRFW.DropList.Spirits] HideSections).
  -- Summon menu VM: spec.cards(series) answers the cards to list (chara_param ids) for a series tab (the game's series
  -- type; 0 = the «all» tab), spec.title the screen's title text id.
  function V.register(spec)
    if type(spec) ~= "table" or type(spec.id) ~= "string" then
      return false, "VRFW.spirit_list_view.register: an id is required"
    end
    for i, v in ipairs(V.views) do
      if v.id == spec.id then
        V.views[i] = spec
        return true
      end
    end
    V.views[#V.views + 1] = spec
    return true
  end

  --- Advanced: The first registered view that exists now; nil when none.
  function V.active()
    for _, v in ipairs(V.views) do
      if type(v.when) ~= "function" then
        return v
      end
      local ok, on = pcall(v.when)
      if not ok then
        log("view", v.id, "when failed:", tostring(on))
      elseif on then
        return v
      end
    end
    return nil
  end

  --- Advanced: The view the summon menu opening now shows (opened from the team dock while a view exists); nil when the
  --- screen opens as the game's own spirit list. Asked at the opening, before the retail OnInit. The team dock is the
  --- opener when it is open below (MENU_DEF.GetParentMenuID answers the root menu of the game's list, never the dock);
  --- a summon presentation's opening stays the game's.
  function V.opening()
    if VRFW.host.menu_command(VRFW.commands.IS_EXIST_MENU_OBJECT, VRFW.name_ids.soccer_team_dock_menu) ~= true then
      return nil
    end
    if VRFW.summon_presentation ~= nil and VRFW.summon_presentation.requested() then
      return nil
    end
    return V.active()
  end

  VRFW.spirit_list_view = V
end
