-- lua_patch.scope: wraps SetupCharaSkillItem SetupPersonalPlateCharaSkillItem SetSkillItemLayerName

-- VRFW.ui_plates' retail fill wraps (066_ui_plates.lua is the library, loaded on first use): the retail fills of a move
-- row, wrapped while the menu's patches load where this menu has them (personal_plate_inc); after each fill the kept
-- move plates of the filled instance get their parts back (VRFW.ui_plates.move_plate.after_retail_fill).
do
  -- function -> its instance argument
  local RETAIL_FILLS = {SetupCharaSkillItem = 3, SetupPersonalPlateCharaSkillItem = 2}
  for name, inst_arg in pairs(RETAIL_FILLS) do
    -- VRFW.host.wrap leaves a menu without that function alone.
    VRFW.host.wrap(name, function(game_fill)
      return function(...)
        local r = table.pack(game_fill(...))
        VRFW.ui_plates.move_plate.after_retail_fill((select(inst_arg, ...)))
        return table.unpack(r, 1, r.n)
      end
    end, {id = "VRFW.ui_plates.retail_fill." .. name})
  end
end

-- The screen's move row setting (personal_plate_inc SetSkillItemLayerName: the layer the retail move fills draw on,
-- the detail page, ...). Retail has no getter: the setter only writes main-chunk locals. A move plate fill points the
-- setting at its plate for one call and must then leave the screen's own setting as it found it, so the screen's calls
-- are recorded here (a screen sets it once, in OnInit, or before each of its fills) and the fill puts back the last one.
-- Wrapped at load, after the retail chunk and its grafts and before any OnInit, so every call of the screen is seen.
do
  -- personal_plate_inc's own values before any call (its chunk sets the seven locals to 0)
  local INITIAL = table.pack(0, 0, 0, 0, 0, 0, 0)
  local retail = nil     -- the setter under the recorder (calls through it are a fill's own, never recorded)
  local last = nil       -- table.pack of the screen's last call; nil = never called since the script loaded
  local SIL = {}
  --- VRFW.skill_item_layer: the screen's SetSkillItemLayerName setting (personal_plate_inc), recorded from its calls.
  VRFW.skill_item_layer = SIL

  --- VRFW.skill_item_layer.track(): records the screen's SetSkillItemLayerName calls from now on (idempotent; done at
  --- load in every VM that has it). Answers true, or false, why when this VM has no SetSkillItemLayerName.
  function SIL.track()
    return VRFW.host.wrap("SetSkillItemLayerName", function(setter)
      retail = setter
      return function(...)
        last = table.pack(...)
        return setter(...)
      end
    end, {id = "VRFW.skill_item_layer.record"})
  end

  --- VRFW.skill_item_layer.get(): the arguments (a table.pack) of the screen's last SetSkillItemLayerName call, or nil
  --- when it never made one. Never write into the answer.
  function SIL.get()
    return last
  end

  --- VRFW.skill_item_layer.set(...): points the move row setting for a fill of the caller's own (not recorded as the
  --- screen's setting); put it back with VRFW.skill_item_layer.restore().
  function SIL.set(...)
    if retail == nil then
      SIL.track()
    end
    local setter = retail or SetSkillItemLayerName
    return setter(...)
  end

  --- VRFW.skill_item_layer.screen(): the screen's own setting as SetSkillItemLayerName arguments (a table.pack): its
  --- last call, else personal_plate_inc's values before any call. Never write into the answer.
  function SIL.screen()
    return last or INITIAL
  end

  --- VRFW.skill_item_layer.restore(): puts the screen's own setting back (VRFW.skill_item_layer.screen()).
  function SIL.restore()
    local r = SIL.screen()
    return SIL.set(table.unpack(r, 1, r.n))
  end

  SIL.track()
end
