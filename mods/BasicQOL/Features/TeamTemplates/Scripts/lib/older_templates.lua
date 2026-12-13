-- Lua save migration (owner rule 2026-12-02: a migration runs in Lua only when the values it needs live only in game
-- memory): the template files of BasicQOL 0.3.x / 0.4.x (team_templates.bin, .best.bin, .rival) recorded a member by
-- its place among the cards, so they become the JSON documents against the cards of the loaded slot
-- (VRFW.save.card_keys), which a TOML migration cannot read. Runs once per document, when the document does not exist
-- yet; the older file is kept (<stem>.v1.<ext> beside it) and then set aside, never deleted (docs/mods/basicqol.md B4).

local M = {}

-- The older files and their formats (Features/TeamTemplates/card_stores.toml `older`): the templates, their best copy
-- and the rival's record.
M.TEMPLATES = { file = "team_templates.bin", format = "team_templates_v1" }
M.BEST = { file = "team_templates.best.bin", format = "team_templates_v1" }
M.RIVAL = { file = "team_templates.rival", format = "team_templates_rival_v1" }
-- The version the kept copy of an older file is named with.
M.OLDER_VERSION = 1

--- Makes document `name` of `slot` once from its older file `older` (M.TEMPLATES, M.BEST, M.RIVAL); `card_of(h, par, ord)` answers the card id of a member
--- place. Answers the document text; nil when there is no older file; nil, why and true when the older file is damaged;
--- nil and why when the document could not be made from it (the older file then stays where it is).
function M.convert(name, older, slot, card_of, info, warn)
  local old, format = older.file, older.format
  local bytes, why = VRFW.save.doc.read_text(old, slot)
  if bytes == nil then
    if why then return nil, "the older " .. old .. " cannot be read (" .. tostring(why) .. ")" end
    return nil
  end
  -- a member place becomes its card id against the cards of this load only
  if not VRFW.save.card_keys.ready() then return nil, "the older " .. old .. " waits for the slot's cards" end
  local ok, text, bad = pcall(VRFW.save.older_store, format, bytes, card_of)
  if not ok then return nil, "the older " .. old .. " was not read: " .. tostring(text) end
  if not text then return nil, "the older " .. old .. " is unusable: " .. tostring(bad), true end
  local written, where = VRFW.save.doc.write_text(name, text, slot)
  if not written then return nil, name .. " not written: " .. tostring(where) end
  local kept, copy = VRFW.save.doc.keep_old(old, M.OLDER_VERSION, slot)
  if not kept then
    warn("slot " .. slot .. ": no copy of the older " .. old .. " kept (" .. tostring(copy) .. "): it stays where it is")
  else
    local aside, at = VRFW.save.doc.set_aside(old, slot)
    if not aside then warn("slot " .. slot .. ": the older " .. old .. " stays where it is: " .. tostring(at)) end
  end
  info(string.format("slot %d: %s made from the older %s (the older file kept)", slot, name, old))
  return text
end

--- Sets aside the damaged older file `older` of `slot` (kept, never deleted): true, or false and where.
function M.set_aside(older, slot)
  return VRFW.save.doc.set_aside(older.file, slot)
end

return M
