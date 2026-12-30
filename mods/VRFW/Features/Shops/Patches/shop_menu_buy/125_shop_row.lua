-- VRFW › the place of a row of the item shop's list, for what a mod lays over it (a chosen row's mark, a guide's frame).
if VRFW.host ~= nil then
  local own = nil

  --- Advanced: The row of the open item shop's list, for what is laid over it (VRFW.shop_row).
  VRFW.shop_row = {}

  --- Advanced: VRFW.shop_row.get(): { left, width, height, scale, top, bottom }: the row's plate in px of the row's
  --- layout (left = its left edge from the row's origin, the plate centred on it), the scale the row is drawn at, and the
  --- first and last screen y of the list: a mod's (VRFW.shop_row.set), else the game's (options.toml [config.shop_row]).
  --- Call only from a callback.
  function VRFW.shop_row.get()
    if own ~= nil then
      return own
    end
    local row = {}
    for _, key in ipairs({ "left", "width", "height", "scale", "top", "bottom" }) do
      row[key] = VRFW.host.config("VRFW", "shop_row." .. key, "number")
    end
    return row
  end

  --- Advanced: VRFW.shop_row.set(row): a mod that draws the list another way gives its rows' place, every field of
  --- VRFW.shop_row.get, at each opening (nil = the game's again).
  function VRFW.shop_row.set(row)
    own = row
  end
end
