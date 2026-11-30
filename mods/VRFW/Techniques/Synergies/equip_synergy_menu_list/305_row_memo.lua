-- The synergy list's rows are drawn when what they show can have changed, not every frame. The engine calls
-- UpdateItemEquipLine on every frame for every row; the retail body sends about 11 commands a row (icon, name texts,
-- the new mark, the worn tick, the counts) and the category rule's handler redraws its plate and note after it: about
-- 250 commands a frame (owner census 2026-11-30, «a per-frame call loop»). A row is drawn again only when its
-- arguments change (item handle, focus, count) or after an event of the screen that can change what rows show (a
-- press, a function key, a focus or tab change, a layer set-up or open, a layer group change, a sort, a menu opened or
-- closed anywhere: VRFW.menu.presence.version, e.g. the equip confirm window).
if VRFW.host.stem() ~= nil and VRFW.host.HALT ~= nil then
  local STEM = VRFW.host.stem()
  local ID = "VRFW.synergy_rows.memo"
  local rows = {}           -- row instance -> the key it was last drawn with
  local generation = 0      -- bumped by every event that can change what rows show

  local function changed()
    generation = generation + 1
  end

  local function presence_version()
    local presence = VRFW.menu and VRFW.menu.presence
    return presence ~= nil and presence.version() or nil
  end

  -- frame-calls: the engine's per-frame row call; it is let through only when the row's key changed (no game call here)
  VRFW.host.on(STEM, "UpdateItemEquipLine", { id = ID, phase = "before", fn = function(layer, instance, inv, _, focused, count)
    local lit, version = focused == true, presence_version()
    local row = rows[instance]
    if row ~= nil and row.layer == layer and row.inv == inv and row.lit == lit and row.count == count
        and row.version == version and row.generation == generation then
      return VRFW.host.HALT
    end
    if row == nil then
      row = {}
      rows[instance] = row
    end
    row.layer, row.inv, row.lit, row.count, row.version, row.generation = layer, inv, lit, count, version, generation
  end })

  for _, point in ipairs({"OnEnter", "OnFunction", "OnChangeFocus", "OnOpenLayer", "OnSetupLayer", "OnChangeLayerGroup",
      "CallBackSort", "SetStartMenu"}) do
    VRFW.host.on(STEM, point, { id = ID, phase = "after", fn = changed })
  end
  VRFW.host.on(STEM, "FinalizeMenu", { id = ID, phase = "after", create = true, fn = function()
    rows, generation = {}, 0
  end })
end
