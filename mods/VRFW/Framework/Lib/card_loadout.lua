--- Advanced: Library: the card loadout (`VRFW.CardLoadout`, schema 1; docs/framework/card-loadout.md): how many move,
--- equipment and passive slots a card build has and which skill board slots hold the Spirit and the Mix, read once from
--- the active mods' declarations (the later mod in load order wins).

local M = {}

--- Advanced: The declaration type of the card loadout.
M.TYPE = "VRFW.CardLoadout"

local _, warn = VRFW.logger("card_loadout")

local LOADOUT = nil   -- the winning loadout, false when no active mod declares one

--- Advanced: The card loadout of the active mods ({ key, moves, spirit_slot, mix_slot, equipment, passives }; a slot 0
--- = none), nil when no active mod declares one (the game's own slots).
function M.get()
  if LOADOUT ~= nil then return LOADOUT or nil end
  LOADOUT = false
  local schema, why = VRFW.declarations.schema(M.TYPE)
  if not schema then
    warn(tostring(why))
    return nil
  end
  for _, d in ipairs(VRFW.declarations.load(schema, warn)) do
    local v = d.v
    local engine = VRFW.config("limits.equipped_moves", nil)
    if d.entry == "CardLoadout" and engine ~= nil and tonumber(v.moves) > engine then
      warn(string.format("%s: %s move slots, above the %s a card equips in the game ([config.limits] equipped_moves): left out",
        tostring(d.key), tostring(v.moves), tostring(engine)))
    elseif d.entry == "CardLoadout" then
      LOADOUT = { key = d.key, moves = tonumber(v.moves), spirit_slot = tonumber(v.spirit_slot) or 0,
        mix_slot = tonumber(v.mix_slot) or 0, equipment = tonumber(v.equipment), passives = tonumber(v.passives) }
    end
  end
  return LOADOUT or nil
end

--- Advanced: The card loadout a mod's code needs (see M.get); an error naming `who` when no active mod declares one.
function M.required(who)
  local l = M.get()
  if l == nil then error(string.format("%s: no active mod declares a %s", tostring(who), M.TYPE)) end
  return l
end

return M
