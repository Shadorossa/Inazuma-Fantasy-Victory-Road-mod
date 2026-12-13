-- The plate redraws its card as a new player when the build he wears changes under it: a screen that wears a set on him
-- (VRFW.team_loadout.set_wear) sends VRFW.team_loadout_setup.WORN_EVENT with his handle (the setup holds the name, so
-- the plate does not load the team loadout library). Every set card of a bank is the same
-- handle, so the hand-over of that handle drew nothing new (owner 2026-12-09: the moves and the outfit of the last set
-- seen). The redraw is the plate's own player path with its redraw flag (retail UpdateCharaStHdlPersonalPlate(handle,
-- page, page type, true)); a part that keeps per-player state reads VRFW.plate_redraw.handle while it runs and counts
-- what it filled (VRFW.plate_redraw.note), and one loader.log line per redraw names what was filled. Event-driven: nothing
-- runs per frame. Definitions only at load.
if VRFW.plate_redraw == nil and VRFW.host.stem() ~= nil then
  local STEM = VRFW.host.stem()
  local R = { handle = nil, filled = {} }
  --- Advanced: Namespace of the plate's redraw of a card whose build changed: `handle` (the card redrawn now, nil
  --- outside a redraw) and `note(part)`.
  VRFW.plate_redraw = R
  local log = VRFW.logger.new("VRFW.plate_redraw")

  --- Advanced: Counts one fill of part `part` (a move row, the model) in the running redraw (no-op outside one).
  function R.note(part)
    if R.handle ~= nil then
      R.filled[part] = (R.filled[part] or 0) + 1
    end
  end

  -- The card the plate shows (retail GetPersonalPlateSelectCharaStHdl), nil when none.
  local function shown()
    local get = _ENV.GetPersonalPlateSelectCharaStHdl
    if type(get) ~= "function" then
      return nil
    end
    local ok, hdl = pcall(get)
    return ok and type(hdl) == "number" and hdl ~= 0 and hdl or nil
  end

  local function fills_text()
    local parts = {}
    for part, n in pairs(R.filled) do
      parts[#parts + 1] = part .. " " .. n
    end
    table.sort(parts)
    return #parts > 0 and table.concat(parts, ", ") or "nothing"
  end

  local function redraw(handle)
    if type(handle) ~= "number" or handle == 0 or shown() ~= handle then
      return
    end
    local page = type(GetNowPageIdx) == "function" and GetNowPageIdx() or 0
    local page_type = type(GetPersonalPlatePageType) == "function" and GetPersonalPlatePageType(page) or nil
    R.handle, R.filled = handle, {}
    local ok, err = pcall(UpdateCharaStHdlPersonalPlate, handle, page, page_type, true)
    R.handle = nil
    log("card", VRFW.ids.hex_text(handle), "redrawn as a new player (build changed), page", page, "type",
      tostring(page_type), "filled:", fills_text(), ok and "" or ("failed: " .. tostring(err)))
  end

  VRFW.host.on(STEM, "OnInit", { id = "VRFW.plate_redraw.listen", phase = "after", create = true, fn = function()
    VRFW.menu_event.on(VRFW.team_loadout_setup.WORN_EVENT, VRFW.crc32(STEM), "VRFW.plate_redraw@" .. STEM, redraw)
  end })
end
