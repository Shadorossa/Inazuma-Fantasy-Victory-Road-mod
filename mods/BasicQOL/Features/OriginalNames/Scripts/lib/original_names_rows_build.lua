-- Original names library: the build of the changed text rows of one language and kind (derived tables
-- `original_names.<kind>.<lang>`, module form since 2026-12-11). It runs in a VM of its own (VRFW.derived). Parts:
-- { kind = "chara" | "team", lang, sig (the selection's signature), ids (the chosen rows), ja_ids, ja_names,
-- team_names } (original_names.lua build_one).
local T = require "lib/original_names_tables"

return function(p)
  local over, n
  if p.kind == "chara" then
    -- only the chosen characters' rows: the whole tables (~21k rows each) cost ~100 ms a language for a few names
    local dub, e1 = VRFW.files.text_rows(T.text_key(p.lang, T.CHARA), p.ids)
    if not dub then
      error(e1, 0)
    end
    local roma, e2 = VRFW.files.text_rows(T.text_key(p.lang, T.ROMA), p.ids)
    if not roma then
      error(e2, 0)
    end
    over, n = T.chara_overrides(dub, roma, p.ids)
  else
    local rows, e = VRFW.files.text_rows(T.text_key(p.lang, T.TEAM), p.ja_ids)
    if not rows then
      error(e, 0)
    end
    over, n = T.team_overrides(p.ja_names, rows, p.ids, p.team_names)
  end
  return { over = over, n = n }
end
