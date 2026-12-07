-- lua_patch.scope: lazy

-- VRFW.row_memo: a list's rows are drawn when what they show can have changed, not every frame. The engine calls a
-- list script's row function (UpdateItemEquipLine of the equipment, synergy... pickers) on every frame for every row,
-- and its retail body sends about 11 commands a row (owner census 2026-11-30 and 2026-12-03, «a per-frame call
-- loop»). A row is drawn again only when its arguments change (item handle, focus, counts) or after an event of the
-- screen that can change what rows show (`points`), or when a menu opens or closes anywhere
-- (VRFW.menu.presence.version, e.g. the equip confirm window). Defines functions only: no engine call at load time.
if VRFW.row_memo == nil then
  local M = {}
  --- Advanced: Namespace: memo of a list's per-frame row calls.
  VRFW.row_memo = M

  local function presence_version()
    local presence = VRFW.menu and VRFW.menu.presence
    return presence ~= nil and presence.version() or nil
  end

  -- True when `row` holds the version, generation and every argument of this call.
  local function same(row, version, generation, n, ...)
    if row.version ~= version or row.generation ~= generation or row.n ~= n then
      return false
    end
    for i = 1, n do
      if row[i] ~= select(i, ...) then
        return false
      end
    end
    return true
  end

  local function keep(row, version, generation, n, ...)
    row.version, row.generation, row.n = version, generation, n
    for i = 1, n do
      row[i] = select(i, ...)
    end
  end

  --- VRFW.row_memo.install(stem, id, row_point, points): menu `stem` runs its row function `row_point` (arguments:
  --- layer, instance, ...) only when the row's arguments changed or after one of the screen's `points` ran; `id` is
  --- the host entry id ("<mod>.<name>"). The memo is dropped at FinalizeMenu. Safe at load.
  function M.install(stem, id, row_point, points)
    local rows = {}           -- row instance -> the arguments it was last drawn with
    local generation = 0      -- bumped by every event that can change what rows show

    -- frame-calls: the engine's per-frame row call; it is let through only when the row's key changed (no game call here)
    VRFW.host.on(stem, row_point, { id = id, phase = "before", fn = function(layer, instance, ...)
      local n, version = select("#", ...) + 1, presence_version()
      local row = rows[instance]
      -- no presence version (no menu news reaches this script, VRFW.menu.presence.version): every row is drawn, as a
      -- menu that opened or closed elsewhere could change it unseen
      if version ~= nil and row ~= nil and same(row, version, generation, n, layer, ...) then
        return VRFW.host.HALT
      end
      if row == nil then
        row = {}
        rows[instance] = row
      end
      keep(row, version, generation, n, layer, ...)
    end })

    local function changed()
      generation = generation + 1
    end
    for _, point in ipairs(points) do
      VRFW.host.on(stem, point, { id = id, phase = "after", fn = changed })
    end
    VRFW.host.on(stem, "FinalizeMenu", { id = id, phase = "after", create = true, fn = function()
      rows, generation = {}, 0
    end })
  end
end
