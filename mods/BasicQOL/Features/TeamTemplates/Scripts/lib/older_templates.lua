-- Lua save migration (owner rule 2026-12-02: a migration runs in Lua only when the values it needs live only in game
-- memory): the template files of BasicQOL 0.3.x / 0.4.x (team_templates.bin, .best.bin, .rival) recorded a member by
-- its place among the cards, so they become the JSON documents against the cards of the loaded slot
-- (VRFW.save.card_keys), which a TOML migration cannot read. Runs once per document, when the document does not exist
-- yet; the older file is kept (<stem>.v1.<ext> beside it) and then set aside, never deleted (docs/mods/basicqol.md B4).

local M = {}

-- The older files, their formats and the version their kept copy is named with: the templates, their best copy and the
-- rival's record.
M.TEMPLATES = { file = "team_templates.bin", format = "team_templates_v1", version = 1 }
M.BEST = { file = "team_templates.best.bin", format = "team_templates_v1", version = 1 }
M.RIVAL = { file = "team_templates.rival", format = "team_templates_rival_v1", version = 1 }

--- Makes document `name` of `slot` once from its older file `older` (M.TEMPLATES, M.BEST, M.RIVAL); `card_of(h, par, ord)`
--- answers the card id of a member place. Answers as VRFW.save.doc.from_older, and nothing is made before the slot's
--- cards are in memory: a member place becomes its card id against the cards of this load only.
function M.convert(name, older, slot, card_of)
  if not VRFW.save.card_keys.ready() then
    local bytes, why = VRFW.save.doc.read_text(older.file, slot)
    if bytes == nil and not why then return nil end
    return nil, "the older " .. older.file .. " waits for the slot's cards"
  end
  return VRFW.save.doc.from_older(name, older, slot, card_of)
end

--- Sets aside the damaged older file `older` of `slot` (kept, never deleted): true, or false and where.
function M.set_aside(older, slot)
  return VRFW.save.doc.set_aside(older.file, slot)
end

return M
