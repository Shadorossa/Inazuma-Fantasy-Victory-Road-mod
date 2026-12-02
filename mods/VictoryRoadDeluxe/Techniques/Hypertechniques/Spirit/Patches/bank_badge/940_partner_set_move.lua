-- A miximax never locks the partner's own card (owner 2026-12-02): a fusion that names no partner set (made before sets existed, or with his own card while he had no set) gets a new set of the partner, a copy of what he wears now, and its lock moves onto that set. Runs when a bank opens, before its list is drawn; a fusion moved once names its set and is never asked again. Definitions only at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.partner_set_move = type(VictoryRoadDeluxe.partner_set_move) == "table" and VictoryRoadDeluxe.partner_set_move or {}
local stem = VRFW.host.stem()
if stem ~= nil and VictoryRoadDeluxe.partner_set_move[stem] == nil then
  VictoryRoadDeluxe.partner_set_move[stem] = true
  local ID = "VictoryRoadDeluxe.partner_set_move"
  local UNSET = VRFW.crc32("CMND_VICTORYROADDELUXE_MIXIMAX_UNSET")              -- () -> base, partner, ...
  local PARTNER_SET = VRFW.crc32("CMND_VICTORYROADDELUXE_MIXIMAX_PARTNER_SET")  -- (base, set slot) -> kept

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("VictoryRoadDeluxe partner set move")
    logger(...)
  end

  -- A new set of partner `partner` copied from what he wears now (the extra builds' rule): its slot, or nil and why.
  local function new_set(partner)
    local B, TL = VictoryRoadDeluxe.card_builds, VRFW.team_loadout
    if B == nil or TL == nil then
      return nil, "no card builds"
    end
    local text, match = B.encode(partner, B.current(partner), "")
    if text == nil then
      return nil, "his build cannot be read"
    end
    return TL.set_create(partner, text, match)
  end

  VRFW.host.on(stem, "OnInit", { id = ID .. ".move", phase = "before", fn = function()
    local list = table.pack(VRFW.host.command(UNSET))
    for i = 1, list.n - 1, 2 do
      local base, partner = list[i], list[i + 1]
      if type(base) == "number" and type(partner) == "number" then
        local slot, why = new_set(partner)
        if slot == nil then
          -- every set slot of the partner is taken: the lock stays on his own card until one is free
          log("fusion", VRFW.ids.hex_text(base), "partner", VRFW.ids.hex_text(partner), "no new set:", tostring(why))
        else
          local kept = VRFW.host.command(PARTNER_SET, base, slot) == true
          log("fusion", VRFW.ids.hex_text(base), "partner", VRFW.ids.hex_text(partner), "-> set", slot, kept and "kept" or "NOT kept")
          if not kept then
            -- the fusion still names his own card: the set made for it goes again, so a later bank open does not pile up sets
            VRFW.team_loadout.set_delete(partner, slot)
          end
        end
      end
    end
  end })
end
