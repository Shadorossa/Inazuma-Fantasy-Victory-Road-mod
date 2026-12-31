-- A miximax belongs to a set on both sides, never to the player himself (owner 2026-12-15, the partner since 2026-12-02): a fusion stored before that (with the base's own card, e.g. Mark with Mystral, or with the partner's own card) moves by itself onto new sets: the base gets his set «Miximax: <partner>» (his miximax extra build with that partner, a copy of what he wears now, worn while the pair moves so its Mix slot holds the carrier; the Mix slot of what he wears again is then emptied in the same step, so no carrier stays there without effect) and the partner a new set, a copy of what he wears now. Runs when a bank opens, before its list is drawn; a fusion moved once names its sets and is never asked again, and no pair is lost: the store keeps the old entry until the new one is stored, and a set made for a move that failed goes again. Definitions only at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.partner_set_move = type(VictoryRoadDeluxe.partner_set_move) == "table" and VictoryRoadDeluxe.partner_set_move or {}
local stem = VRFW.host.stem()
if stem ~= nil and VictoryRoadDeluxe.partner_set_move[stem] == nil then
  VictoryRoadDeluxe.partner_set_move[stem] = true
  local ID = "VictoryRoadDeluxe.partner_set_move"
  local UNSET = VRFW.commands.VICTORYROADDELUXE_MIXIMAX_UNSET        -- () -> base, partner, base set, partner set, ...
  local SETS_PUT = VRFW.commands.VICTORYROADDELUXE_MIXIMAX_SETS_PUT  -- (base, old base set, base set, partner set) -> kept
  local LOOSE = VRFW.commands.VICTORYROADDELUXE_MIXIMAX_LOOSE_CARRIER -- (base) -> emptied
  local FIELDS = 4                                                   -- the values UNSET answers per fusion

  local log = VRFW.logger.new("VictoryRoadDeluxe partner set move")

  -- Moves the fusion of base `base`'s set `base_set` (0 = his own card) with partner `partner`'s set `partner_set` (0 =
  -- his own card) onto sets of both.
  local function move(base, partner, base_set, partner_set)
    local B, TL = VictoryRoadDeluxe.card_builds, VRFW.team_loadout
    if B == nil or TL == nil then
      log("fusion", VRFW.ids.hex_text(base), "not moved: no card builds")
      return
    end
    local new_partner_set = 0
    if partner_set == 0 then
      local slot, why = B.create_copy(partner)
      if slot == nil then
        -- every set slot of the partner is taken: the fusion waits for a later bank
        log("fusion", VRFW.ids.hex_text(base), "partner", VRFW.ids.hex_text(partner), "no new set:", tostring(why))
        return
      end
      partner_set, new_partner_set = slot, slot
    end
    local old, worn, undo_base = base_set, false, function() end
    if base_set == 0 then
      local slot, how = B.create_extra(base, "miximax", partner)
      if slot ~= nil then
        undo_base = function() return (how == "set" and TL.set_delete or TL.extra_delete)(base, slot) end
      end
      worn = slot ~= nil and TL.set_wear(base, slot) == true
      if not worn then
        log("fusion", VRFW.ids.hex_text(base), "no set of his:", tostring(slot), tostring(how))
        undo_base()
        if new_partner_set ~= 0 then TL.set_delete(partner, new_partner_set) end
        return
      end
      base_set = slot
    end
    local kept = VRFW.host.command(SETS_PUT, base, old, base_set, partner_set) == true
    if worn then
      TL.set_wear(base, nil)
      if kept then
        -- what he wears again (his own card or a team set) keeps no carrier the fusion no longer uses
        VRFW.host.command(LOOSE, base)
      end
    end
    log("fusion", VRFW.ids.hex_text(base), "set", old, "->", base_set, "partner", VRFW.ids.hex_text(partner), "set",
      partner_set, kept and "kept" or "NOT kept")
    if not kept then
      undo_base()
      if new_partner_set ~= 0 then TL.set_delete(partner, new_partner_set) end
    end
  end

  VRFW.host.on(stem, "OnInit", { id = ID .. ".move", phase = "before", fn = function()
    local list = table.pack(VRFW.host.command(UNSET))
    for i = 1, list.n - FIELDS + 1, FIELDS do
      local base, partner, base_set, partner_set = list[i], list[i + 1], list[i + 2], list[i + 3]
      if type(base) == "number" and type(partner) == "number" then
        move(base, partner, tonumber(base_set) or 0, tonumber(partner_set) or 0)
      end
    end
  end })
end
