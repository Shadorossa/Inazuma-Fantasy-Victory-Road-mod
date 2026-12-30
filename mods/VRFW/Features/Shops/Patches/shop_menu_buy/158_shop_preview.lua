-- VRFW › the shop's kit and outfit preview loads one item at a time (docs/framework/outfits.md §4.8).
if VRFW.host ~= nil then
  local STEM = "shop_menu_buy"
  local ID = "VRFW.shop_preview"
  local LAYER = VRFW.name_ids.shop01_01_list_base   -- the layer of the preview's models
  local CLOTHES_MADE = "VRFW.outfit_clothes"   -- menu feed: how many kits had their clothes made in the background

  local Preview = {}
  --- Internal: the shop's preview: an item waits here until it can be shown without stopping the game.
  VRFW.shop_preview = Preview

  -- the item that waits (nil: none), whether the shown one's models still build, whether something it waits for came in,
  -- whether a wearer's clothes are missing, and whether this menu hears both events (nil: not asked yet)
  local wanted, building, due, undressed, hears = nil, false, false, false, nil

  local function came_in()
    due = true
  end

  -- true when both events reach this menu; without them nothing waits, as in the game
  local function listening()
    if hears == nil then
      local ok, why = VRFW.menu_event.on(VRFW.menu_event.MODEL_BUILT, 0, ID, came_in)
      hears = (ok or why == VRFW.menu_event.LATER) and VRFW.menu_event.listen(CLOTHES_MADE, ID, came_in)
    end
    return hears
  end

  -- true when every model of the preview is in (t21: the characters asked for, 0 = none in that place)
  local function built()
    local h = VRFW.host.locals(STEM) or {}
    local count, asked = h.n5, h.t21
    if type(count) ~= "number" or type(asked) ~= "table" then return true end
    for slot = 0, count - 1 do
      if (asked[slot + 1] or 0) ~= 0 and VRFW.host.menu_command(VRFW.commands.MODEL_COMPLETE, LAYER, 0, slot) ~= true then
        return false
      end
    end
    return true
  end

  --- Internal: whether character `chara` can wear kit `uniform` now. When its clothes for that body are not made yet they are made in the background, and the item shown now waits for them.
  function Preview.dressed(uniform, chara)
    if not hears or VRFW.host.command(VRFW.commands.VRFW_OUTFIT_READY, uniform, chara) ~= false then return true end
    undressed = true
    return false
  end

  -- The outermost handler: a model that still loads is never dropped for the next one (the game would close its files and
  -- wait for the disk, docs/framework/emblem-grid.md «One preview at a time»). Only the last item asked for waits.
  VRFW.host.on(STEM, "ChangeCharaModels", { id = ID, phase = "around", priority = -1000, fn = function(nxt, item, ...)
    wanted = nil
    if type(item) ~= "number" or item == 0 or not listening() then return nxt(item, ...) end
    if building and not built() then
      wanted = item
      return
    end
    undressed = false
    nxt(item, ...)
    if undressed then
      wanted, building = item, false
    else
      building = true
    end
  end })

  -- The focus or the view changed: what waited is no longer asked for (the game asks again for what it shows now).
  local function forget()
    wanted = nil
  end
  VRFW.host.on(STEM, "UpdateSelectItemInfo", { id = ID .. ".focus", phase = "before", fn = forget })
  VRFW.host.on(STEM, "ChangeUniformModelView", { id = ID .. ".view", phase = "before", fn = forget })
  VRFW.host.on(STEM, "ResetCharaModelAll", { id = ID .. ".reset", phase = "before", fn = forget })

  VRFW.host.on(STEM, "Step", { id = ID .. ".step", phase = "after", fn = function()
    if not due then return end
    due = false
    if wanted ~= nil then ChangeCharaModels(wanted) end
  end })
end
