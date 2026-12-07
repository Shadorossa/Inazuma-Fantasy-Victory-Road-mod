-- The team dock's «Espíritu» row (it opens soccer_summon_menu, the spirit list) leaves the list while the loaded save
-- hides the player-spirit screens ([VRFW.DropList.Spirits] HideSections, docs/framework/drops.md §5f), unless a mod's
-- spirit list view exists (VRFW.spirit_list_view, docs/framework/spirit-list-view.md): then the row stays with the
-- view's name and help, and the list shows the view's cards. The rule lives in the dock's own folder, so only the
-- dock's VM declares it. Declared at load, before the retail OnInit; half_rows asks `when` at each list setup and
-- shifts the other rows' indices.
if VRFW.team_dock ~= nil and VRFW.team_dock.half_rows ~= nil and type(VRFW.spirit_policy) == "table" then
  local STEM = "soccer_team_dock_menu"
  local SPIRIT_ROW = 1 -- soccer_team_dock_menu row kind of «Espíritu»
  local RETAIL_NAME = 4249959678 -- its name text, also the header the dock shows while the spirit list is open
  local retail_texts = nil -- the row's retail { itemName, itemExplation }, kept while a view renames it

  -- The row's texts (the retail list's text table, kind + 1): the view's, or the retail ones again.
  local function name_row(view)
    local L = VRFW.host.locals(STEM)
    local row = L ~= nil and type(L.t2) == "table" and L.t2[SPIRIT_ROW + 1] or nil
    if type(row) ~= "table" then
      return
    end
    retail_texts = retail_texts or { row.itemName, row.itemExplation }
    if view ~= nil then
      row.itemName = view.row_name or retail_texts[1]
      row.itemExplation = view.row_help or retail_texts[2]
    else
      row.itemName, row.itemExplation = retail_texts[1], retail_texts[2]
    end
  end

  local function view_now()
    return VRFW.spirit_list_view ~= nil and VRFW.spirit_list_view.active() or nil
  end

  VRFW.team_dock.half_rows.add({
    id = VRFW.spirit_policy.OWNER .. ".team_dock",
    remove = { SPIRIT_ROW },
    when = function()
      local view = view_now()
      name_row(view)
      return view == nil and VRFW.spirit_policy.sections_hidden()
    end,
  })

  -- the header the dock shows while the spirit list is open: the view's row name
  VRFW.host.wrap("SwapHeaderText", function(retail)
    return function(text, ...)
      if text == RETAIL_NAME then
        local view = view_now()
        if view ~= nil and type(view.row_name) == "number" then
          return retail(view.row_name, ...)
        end
      end
      return retail(text, ...)
    end
  end)
end
